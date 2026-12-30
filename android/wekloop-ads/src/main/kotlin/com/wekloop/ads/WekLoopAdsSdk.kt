package com.wekloop.ads

import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URI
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
    val adUnitId: String,
    val eventToken: String? = null,
    val rewardReceipt: String? = null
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

    private val telRegex = Regex("^\\+?[0-9][0-9\\-.\\s()]{4,22}$")

    fun sanitizeHttpsUrl(raw: String?): String? {
        val trimmed = raw?.trim().orEmpty()
        if (trimmed.isEmpty()) return null
        return runCatching {
            val uri = URI(trimmed)
            val scheme = uri.scheme?.lowercase()
            if (scheme == "https" && !uri.host.isNullOrBlank() && uri.userInfo.isNullOrEmpty()) {
                uri.toString()
            } else {
                null
            }
        }.getOrNull()
    }

    fun sanitizeDestinationUri(raw: String?): Uri? {
        val trimmed = raw?.trim().orEmpty()
        if (trimmed.isEmpty()) return null
        val https = sanitizeHttpsUrl(trimmed)
        if (https != null) return Uri.parse(https)
        if (trimmed.lowercase().startsWith("tel:")) {
            val number = trimmed.substring(4)
            if (!number.contains('*') && !number.contains('#') && !number.contains('%') && telRegex.matches(number)) {
                return Uri.parse(trimmed)
            }
        }
        return null
    }

    private fun validateApiBaseUrl(raw: String): String {
        val cleaned = raw.trim().trimEnd('/')
        val uri = runCatching { URI(cleaned) }.getOrNull()
            ?: throw IllegalArgumentException("Invalid WekLoop Ads API base URL.")
        val host = uri.host?.lowercase().orEmpty()
        val scheme = uri.scheme?.lowercase().orEmpty()
        if (host.isBlank() || !uri.userInfo.isNullOrEmpty()) {
            throw IllegalArgumentException("Invalid WekLoop Ads API base URL.")
        }
        val isLoopback = host == "localhost" || host == "127.0.0.1" || host == "::1" || host == "10.0.2.2"
        require(scheme == "https" || (scheme == "http" && isLoopback)) {
            "WekLoop Ads API base URL must use HTTPS."
        }
        return cleaned
    }

    fun initialize(
        apiKey: String,
        apiBaseUrl: String = "https://api.wekloop.com/v1",
        country: String? = null
    ) {
        this.apiKey = apiKey.trim()
        this.apiBaseUrl = validateApiBaseUrl(apiBaseUrl)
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
                val safeDest = c.optString("destinationUrl", "https://wekloop.com")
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
                        imageUrl = sanitizeHttpsUrl(c.optString("imageUrl")),
                        playbackUrl = sanitizeHttpsUrl(c.optString("playbackUrl")),
                        ctaLabel = c.optString("ctaLabel", "Learn More"),
                        destinationUrl = sanitizeDestinationUri(safeDest)?.toString() ?: "https://wekloop.com"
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

    /**
     * Verifies rewarded ad completion with the server and returns the JSON response
     * containing a server-signed `rewardReceipt` when valid.
     */
    suspend fun recordRewardComplete(
        eventToken: String,
        watchDurationMs: Int,
        deviceId: String? = null,
        userId: String? = null,
        customData: String? = null
    ): JSONObject? = withContext(Dispatchers.IO) {
        val payload = JSONObject().apply {
            put("eventToken", eventToken)
            put("watchDurationMs", watchDurationMs)
            if (!deviceId.isNullOrBlank()) put("deviceId", deviceId)
            if (!userId.isNullOrBlank()) put("userId", userId.trim())
            if (!customData.isNullOrBlank()) put("customData", customData.trim())
        }
        runCatching {
            val res = postJson("/ads-sdk/reward-complete", payload)
            if (res.optBoolean("verified", false)) res else null
        }.getOrNull()
    }

    private fun postJson(path: String, body: JSONObject): JSONObject {
        val key = apiKey?.takeIf { it.isNotBlank() }
            ?: throw IllegalStateException("Call WekLoopAdsSdk.initialize(apiKey = ...) first.")
        val url = URL("$apiBaseUrl$path")
        val conn = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 8000
            readTimeout = 8000
            instanceFollowRedirects = false
            doOutput = true
            setRequestProperty("Content-Type", "application/json; charset=utf-8")
            setRequestProperty("x-wekloop-sdk-key", key)
        }
        return try {
            conn.outputStream.use { out ->
                out.write(body.toString().toByteArray(Charsets.UTF_8))
            }
            val code = conn.responseCode
            if (code !in 200..299) {
                return JSONObject().apply {
                    put("ok", false)
                    put("fill", false)
                    put("reason", "http_$code")
                    put("fallbackToAdMob", true)
                }
            }
            val text = conn.inputStream?.let { BufferedReader(InputStreamReader(it, Charsets.UTF_8)).readText() }.orEmpty()
            if (text.isBlank()) JSONObject() else JSONObject(text)
        } finally {
            conn.disconnect()
        }
    }
}
