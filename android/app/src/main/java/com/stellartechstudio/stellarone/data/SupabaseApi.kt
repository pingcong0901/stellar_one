package com.stellartechstudio.stellarone.data

import android.content.SharedPreferences
import androidx.core.content.edit
import com.stellartechstudio.stellarone.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/**
 * Minimal Supabase client (Auth + PostgREST + Edge Functions) over HttpURLConnection.
 *
 * Only the public anon key ships in the app; every data request carries the signed-in user's
 * access token, so row-level security decides what each role can read or write. Stripe and
 * Anthropic secrets stay in Supabase Edge Function secrets.
 */
class SupabaseApi(
    private val prefs: SharedPreferences,
    private val baseUrl: String = BuildConfig.SUPABASE_URL,
    private val anonKey: String = BuildConfig.SUPABASE_ANON_KEY,
) {
    data class Session(
        val accessToken: String,
        val refreshToken: String,
        /** Epoch seconds. */
        val expiresAt: Long,
        val userId: String,
        val email: String,
    )

    sealed class Error(val code: String? = null) : Exception(code) {
        data object Network : Error("network")
        /** Session missing or expired and could not be refreshed: the user has to sign in again. */
        data object SignedOut : Error("signed_out")
        class Http(val status: Int, code: String?, val body: String? = null) : Error(code)
    }

    private data class Response(val status: Int, val text: String)

    private val refreshLock = Mutex()

    /** Called when the stored session becomes unusable (refresh token revoked / expired). */
    var onSignedOut: (() -> Unit)? = null

    var session: Session? = loadSession()
        private set

    // ---- Auth ----

    suspend fun signIn(email: String, password: String): Session {
        val body = JSONObject().put("email", email).put("password", password)
        val response = send("POST", "/auth/v1/token?grant_type=password", body.toString(), token = null)
        return storeSession(parseAuth(response))
    }

    /** Returns null when the project requires email confirmation before the first sign-in. */
    suspend fun signUp(email: String, password: String, fullName: String, locale: String): Session? {
        val body = JSONObject()
            .put("email", email)
            .put("password", password)
            .put("data", JSONObject().put("full_name", fullName).put("locale", locale))
        val response = send("POST", "/auth/v1/signup", body.toString(), token = null)
        val json = JSONObject(response.text)
        return if (json.has("access_token")) storeSession(parseAuth(response)) else null
    }

    suspend fun recoverPassword(email: String) {
        send("POST", "/auth/v1/recover", JSONObject().put("email", email).toString(), token = null)
    }

    /** Re-checks a password without replacing the current session (used before changing it). */
    suspend fun verifyPassword(email: String, password: String): Boolean = try {
        val body = JSONObject().put("email", email).put("password", password)
        send("POST", "/auth/v1/token?grant_type=password", body.toString(), token = null)
        true
    } catch (e: Error.Http) {
        if (e.status == 400) false else throw e
    }

    /** PUT /auth/v1/user — change email (sends a confirmation link) or password. */
    suspend fun updateUser(changes: JSONObject) {
        authed("PUT", "/auth/v1/user", changes.toString())
    }

    suspend fun signOut() {
        val current = session ?: return
        runCatching { send("POST", "/auth/v1/logout", null, token = current.accessToken) }
        clearSession()
    }

    fun clearSession() {
        session = null
        prefs.edit { remove(KEY_SESSION) }
    }

    // ---- PostgREST ----

    /** GET /rest/v1/[query], e.g. `so_products?select=*&order=rank`. */
    suspend fun select(query: String): JSONArray = JSONArray(authed("GET", "/rest/v1/$query", null).text.ifBlank { "[]" })

    suspend fun insert(table: String, body: Any, upsert: Boolean = false, returning: Boolean = false): JSONArray {
        val prefer = buildList {
            add(if (returning) "return=representation" else "return=minimal")
            if (upsert) add("resolution=merge-duplicates")
        }.joinToString(",")
        val text = authed("POST", "/rest/v1/$table", body.toString(), prefer).text
        return if (returning && text.isNotBlank()) JSONArray(text) else JSONArray()
    }

    /** PATCH rows matching [filter] (PostgREST syntax, e.g. `id=eq.<uuid>`). */
    suspend fun update(table: String, filter: String, body: JSONObject): JSONArray {
        val text = authed("PATCH", "/rest/v1/$table?$filter", body.toString(), "return=representation").text
        return if (text.isNotBlank()) JSONArray(text) else JSONArray()
    }

    suspend fun delete(table: String, filter: String) {
        authed("DELETE", "/rest/v1/$table?$filter", null, "return=minimal")
    }

    // ---- Edge Functions ----

    /** Calls an Edge Function with the user's JWT. Returns the HTTP status and parsed JSON body. */
    suspend fun invoke(name: String, body: JSONObject, readTimeoutMs: Int = 30_000): Pair<Int, JSONObject?> {
        val response = try {
            authed("POST", "/functions/v1/$name", body.toString(), readTimeoutMs = readTimeoutMs)
        } catch (e: Error.Http) {
            return e.status to e.body?.let { runCatching { JSONObject(it) }.getOrNull() }
        }
        return response.status to runCatching { JSONObject(response.text) }.getOrNull()
    }

    // ---- Internals ----

    private suspend fun authed(
        method: String,
        path: String,
        body: String?,
        prefer: String? = null,
        readTimeoutMs: Int = 20_000,
    ): Response {
        val token = validAccessToken()
        return try {
            send(method, path, body, token, prefer, readTimeoutMs)
        } catch (e: Error.Http) {
            if (e.status != 401) throw e
            // Token revoked or clock skew: refresh once and retry.
            send(method, path, body, refresh(force = true), prefer, readTimeoutMs)
        }
    }

    private suspend fun validAccessToken(): String {
        val current = session ?: throw Error.SignedOut
        val now = System.currentTimeMillis() / 1000
        return if (current.expiresAt - now > 60) current.accessToken else refresh(force = false)
    }

    private suspend fun refresh(force: Boolean): String = refreshLock.withLock {
        val current = session ?: throw Error.SignedOut
        val now = System.currentTimeMillis() / 1000
        if (!force && current.expiresAt - now > 60) return current.accessToken
        try {
            val body = JSONObject().put("refresh_token", current.refreshToken)
            val response = send("POST", "/auth/v1/token?grant_type=refresh_token", body.toString(), token = null)
            storeSession(parseAuth(response)).accessToken
        } catch (e: Error.Http) {
            clearSession()
            onSignedOut?.invoke()
            throw Error.SignedOut
        }
    }

    private suspend fun send(
        method: String,
        path: String,
        body: String?,
        token: String?,
        prefer: String? = null,
        readTimeoutMs: Int = 20_000,
    ): Response = withContext(Dispatchers.IO) {
        val connection = try {
            (URL(baseUrl + path).openConnection() as HttpURLConnection).apply {
                requestMethod = method
                connectTimeout = 15_000
                readTimeout = readTimeoutMs
                setRequestProperty("apikey", anonKey)
                setRequestProperty("Authorization", "Bearer ${token ?: anonKey}")
                setRequestProperty("Accept", "application/json")
                if (prefer != null) setRequestProperty("Prefer", prefer)
                if (body != null) {
                    doOutput = true
                    setRequestProperty("Content-Type", "application/json")
                    outputStream.use { it.write(body.toByteArray()) }
                }
            }
        } catch (e: IOException) {
            throw Error.Network
        }
        try {
            val status = try { connection.responseCode } catch (e: IOException) { throw Error.Network }
            val stream = if (status in 200..299) connection.inputStream else connection.errorStream
            val text = try { stream?.bufferedReader()?.use { it.readText() }.orEmpty() } catch (e: IOException) { throw Error.Network }
            if (status !in 200..299) throw httpError(status, text)
            Response(status, text)
        } finally {
            connection.disconnect()
        }
    }

    private fun httpError(status: Int, text: String): Error.Http {
        val json = runCatching { JSONObject(text) }.getOrNull()
        // Auth uses error_code / error, PostgREST uses code, Edge Functions use error.
        val code = json?.let {
            it.optString("error_code").ifBlank { null }
                ?: it.optString("error").ifBlank { null }
                ?: it.optString("code").ifBlank { null }
        }
        return Error.Http(status, code, text)
    }

    private fun parseAuth(response: Response): Session {
        val json = JSONObject(response.text)
        val user = json.getJSONObject("user")
        val expiresAt = json.optLong("expires_at", 0).takeIf { it > 0 }
            ?: (System.currentTimeMillis() / 1000 + json.optLong("expires_in", 3600))
        return Session(
            accessToken = json.getString("access_token"),
            refreshToken = json.getString("refresh_token"),
            expiresAt = expiresAt,
            userId = user.getString("id"),
            email = user.optString("email"),
        )
    }

    private fun storeSession(value: Session): Session {
        session = value
        prefs.edit {
            putString(
                KEY_SESSION,
                JSONObject()
                    .put("access_token", value.accessToken)
                    .put("refresh_token", value.refreshToken)
                    .put("expires_at", value.expiresAt)
                    .put("user_id", value.userId)
                    .put("email", value.email)
                    .toString(),
            )
        }
        return value
    }

    private fun loadSession(): Session? = prefs.getString(KEY_SESSION, null)?.let { raw ->
        runCatching {
            val json = JSONObject(raw)
            Session(
                json.getString("access_token"),
                json.getString("refresh_token"),
                json.getLong("expires_at"),
                json.getString("user_id"),
                json.optString("email"),
            )
        }.getOrNull()
    }

    companion object {
        private const val KEY_SESSION = "session"

        fun encode(value: String): String = URLEncoder.encode(value, "UTF-8")
    }
}
