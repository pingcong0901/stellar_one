package com.stellartechstudio.stellarone.data

import com.stellartechstudio.stellarone.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID

/** Structured brief the AI advisor keeps up to date while chatting. */
data class AIBrief(
    val title: String,
    val service: ServiceType,
    val budget: String,
    val timeline: Timeline,
    val features: List<Feature>,
    val summary: String,
) {
    data class Feature(val name: String, val must: Boolean)

    /** Text for the request form's "Project details" field. */
    fun details(mustLabel: String, niceLabel: String): String = buildList {
        add(title); add(""); add(summary)
        val must = features.filter { it.must }.map { it.name }
        val nice = features.filterNot { it.must }.map { it.name }
        if (must.isNotEmpty()) { add(""); add("$mustLabel: ${must.joinToString(", ")}") }
        if (nice.isNotEmpty()) add("$niceLabel: ${nice.joinToString(", ")}")
    }.joinToString("\n")
}

/** Client for the `custom-ai` Supabase Edge Function (Claude behind it). */
object AIAdvisor {
    data class Turn(val fromUser: Boolean, val text: String, val id: String = UUID.randomUUID().toString())
    data class Reply(val reply: String, val ready: Boolean, val brief: AIBrief)

    sealed class Error : Exception() {
        data object NotConfigured : Error()
        data object Network : Error()
        data object Server : Error()
    }

    private val timelines = mapOf("1m" to Timeline.ONE_MONTH, "3m" to Timeline.THREE_MONTHS, "flex" to Timeline.FLEXIBLE)
    private val services = mapOf("app" to ServiceType.APP, "web" to ServiceType.WEB, "system" to ServiceType.SYSTEM, "design" to ServiceType.DESIGN)

    suspend fun send(turns: List<Turn>, locale: String): Reply = withContext(Dispatchers.IO) {
        // The local greeting is not part of the model's conversation.
        val conversation = turns.dropWhile { !it.fromUser }
        val body = JSONObject()
            .put("locale", locale)
            .put("messages", JSONArray(conversation.map { JSONObject().put("role", if (it.fromUser) "user" else "assistant").put("content", it.text) }))
        val connection = try {
            (URL("${BuildConfig.SUPABASE_URL}/functions/v1/custom-ai").openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 15_000
                readTimeout = 60_000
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
            val json = runCatching { JSONObject(stream?.bufferedReader()?.use { it.readText() }.orEmpty()) }.getOrNull()
            when {
                status in 200..299 && json != null -> runCatching { parse(json) }.getOrElse { throw Error.Server }
                json?.optString("error") == "ai_not_configured" -> throw Error.NotConfigured
                else -> throw Error.Server
            }
        } finally {
            connection.disconnect()
        }
    }

    private fun parse(json: JSONObject): Reply {
        val b = json.getJSONObject("brief")
        val features = b.getJSONArray("features").let { array ->
            (0 until array.length()).map { i ->
                val f = array.getJSONObject(i)
                AIBrief.Feature(f.getString("name"), f.getString("priority") == "must")
            }
        }
        return Reply(
            reply = json.getString("reply"),
            ready = json.getBoolean("ready"),
            brief = AIBrief(
                title = b.getString("title"),
                service = services[b.getString("service")] ?: ServiceType.APP,
                budget = b.getString("budget"),
                timeline = timelines[b.getString("timeline")] ?: Timeline.THREE_MONTHS,
                features = features,
                summary = b.getString("summary"),
            ),
        )
    }
}
