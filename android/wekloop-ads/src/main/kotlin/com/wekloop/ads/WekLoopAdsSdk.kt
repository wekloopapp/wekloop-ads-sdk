package com.wekloop.ads

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL

enum class WekLoopAdFormat(val wireValue: String) {
    BANNER("banner"),
    IN_FEED("native_card"),
    FULL_SCREEN("interstitial"),
    REWARDED("rewarded");

    companion object {
        fun fromWire(value: String?): WekLoopAdFormat {
            return entries.firstOrNull { it.wireValue == value } ?: BANNER
        }
    }
}

data class WekLoopAdCreative(
    val adUnitId: String,
    val format: WekLoopAdFormat,
    val eventToken: String,
    val isTestMode: Boolean,
    val fallbackToAdMob: Boolean,
    val advertiserName: String,
    val headline: String?,
    val caption: String,
    val imageUrl: String?,
    val playbackUrl: String?,
    val ctaLabel: String,
    val destinationUrl: String
)

data class WekLoopAdReward(
    val type: String,
    val amount: Int,
    val adUnitId: String
)

sealed class WekLoopAdRequestResult {
    data class Filled(val creative: WekLoopAdCreative) : WekLoopAdRequestResult()
    data class NoFill(val reason: String, val shouldFallback: Boolean) : WekLoopAdRequestResult()
}

/**
 * Official Android Kotlin client for the WekLoop Ads Audience Network.
 */
object WekLoopAdsSdk {
    @Volatile
    private var apiKey: String? = null

    @Volatile
    private var apiBaseUrl: String = "https://api.wekloop.com/v1"

    @Volatile
    private var defaultCountry: String? = null

    fun initialize(
        apiKey: String,
        apiBaseUrl: String = "https://api.wekloop.com/v1",
        country: String? = null
    ) {
        this.apiKey = apiKey.trim()
        this.apiBaseUrl = apiBaseUrl.trimEnd('/')
        this.defaultCountry = country?.trim()?.uppercase()
    }

    suspend fun requestAd(
        adUnitId: String,
        country: String? = null,
        deviceId: String? = null
    ): WekLoopAdRequestResult = withContext(Dispatchers.IO) {
        val payload = JSONObject().apply {
            put("adUnitId", adUnitId)
            val resolvedCountry = country?.trim()?.uppercase() ?: defaultCountry
            if (!resolvedCountry.isNullOrBlank()) put("country", resolvedCountry)
            if (!deviceId.isNullOrBlank()) put("deviceId", deviceId)
        }
        return@withContext try {
            val res = postJson("/ads-sdk/request", payload)
            if (!res.optBoolean("fill", false)) {
                WekLoopAdRequestResult.NoFill(
                    reason = res.optString("reason", "no_fill"),
                    shouldFallback = res.optBoolean("fallbackToAdMob", true)
                )
            } else {
                val c = res.optJSONObject("creative") ?: JSONObject()
                WekLoopAdRequestResult.Filled(
                    WekLoopAdCreative(
                        adUnitId = res.optString("adUnitId", adUnitId),
                        format = WekLoopAdFormat.fromWire(res.optString("format")),
                        eventToken = res.optString("eventToken"),
                        isTestMode = res.optBoolean("isTestMode", false),
                        fallbackToAdMob = res.optBoolean("fallbackToAdMob", true),
                        advertiserName = c.optString("advertiserName", "WekLoop"),
                        headline = c.optString("headline").takeIf { it.isNotBlank() },
                        caption = c.optString("caption", ""),
                        imageUrl = c.optString("imageUrl").takeIf { it.isNotBlank() },
                        playbackUrl = c.optString("playbackUrl").takeIf { it.isNotBlank() },
                        ctaLabel = c.optString("ctaLabel", "Learn More"),
                        destinationUrl = c.optString("destinationUrl", "https://wekloop.com")
                    )
                )
            }
        } catch (ex: Exception) {
            WekLoopAdRequestResult.NoFill(reason = ex.message ?: "error", shouldFallback = true)
        }
    }

    suspend fun recordImpression(
        eventToken: String,
        viewDurationMs: Int,
        deviceId: String? = null
    ) = withContext(Dispatchers.IO) {
        val payload = JSONObject().apply {
            put("eventToken", eventToken)
            put("viewDurationMs", viewDurationMs)
            if (!deviceId.isNullOrBlank()) put("deviceId", deviceId)
        }
        runCatching { postJson("/ads-sdk/impression", payload) }
    }

    suspend fun recordClick(
        eventToken: String,
        deviceId: String? = null
    ) = withContext(Dispatchers.IO) {
        val payload = JSONObject().apply {
            put("eventToken", eventToken)
            if (!deviceId.isNullOrBlank()) put("deviceId", deviceId)
        }
        runCatching { postJson("/ads-sdk/click", payload) }
    }

    private fun postJson(path: String, body: JSONObject): JSONObject {
        val key = apiKey?.takeIf { it.isNotBlank() }
            ?: throw IllegalStateException("Call WekLoopAdsSdk.initialize(apiKey = ...) first.")
        val url = URL("$apiBaseUrl$path")
        val conn = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 8000
            readTimeout = 8000
            doOutput = true
            setRequestProperty("Content-Type", "application/json; charset=utf-8")
            setRequestProperty("x-wekloop-sdk-key", key)
        }
        return try {
            conn.outputStream.use { out ->
                out.write(body.toString().toByteArray(Charsets.UTF_8))
            }
            val stream = if (conn.responseCode in 200..299) conn.inputStream else conn.errorStream
            val text = stream?.let { BufferedReader(InputStreamReader(it, Charsets.UTF_8)).readText() }.orEmpty()
            if (text.isBlank()) JSONObject() else JSONObject(text)
        } finally {
            conn.disconnect()
        }
    }
}
