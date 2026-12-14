package com.stellartechstudio.stellarone.data

import com.stellartechstudio.stellarone.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * Talks to the `stripe-payment-sheet` Supabase Edge Function, which creates the
 * PaymentIntent with the secret key and prices the cart on the server.
 */
object Payments {
    data class Session(val clientSecret: String, val publishableKey: String)

    sealed class Error : Exception() {
        /** Stripe keys are not set on the server yet. */
        data object NotConfigured : Error()
        data object Network : Error()
        data class Server(val code: String?) : Error()
    }

    suspend fun createSession(lines: List<CartLine>, email: String?): Session = withContext(Dispatchers.IO) {
        val body = JSONObject().apply {
            put("items", JSONArray(lines.map { JSONObject().put("id", it.product.id).put("quantity", it.quantity) }))
            if (!email.isNullOrBlank()) put("email", email)
        }
        val connection = try {
            (URL("${BuildConfig.SUPABASE_URL}/functions/v1/stripe-payment-sheet").openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 15_000
                readTimeout = 20_000
                doOutput = true
                setRequestProperty("Content-Type", "application/json")
                setRequestProperty("apikey", BuildConfig.SUPABASE_ANON_KEY)
                setRequestProperty("Authorization", "Bearer ${BuildConfig.SUPABASE_ANON_KEY}")
                outputStream.use { it.write(body.toString().toByteArray()) }
            }
        } catch (e: IOException) {
            throw Error.Network
        }
        try {
            val status = try { connection.responseCode } catch (e: IOException) { throw Error.Network }
            val stream = if (status in 200..299) connection.inputStream else connection.errorStream
            val text = stream?.bufferedReader()?.use { it.readText() }.orEmpty()
            val json = runCatching { JSONObject(text) }.getOrNull()
            when {
                status in 200..299 && json != null -> Session(json.getString("paymentIntent"), json.getString("publishableKey"))
                json?.optString("error") == "stripe_not_configured" -> throw Error.NotConfigured
                else -> throw Error.Server(json?.optString("error"))
            }
        } finally {
            connection.disconnect()
        }
    }
}
