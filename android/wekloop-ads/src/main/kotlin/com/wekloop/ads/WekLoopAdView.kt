package com.wekloop.ads

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.AttributeSet
import android.util.TypedValue
import android.view.Gravity
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Drop-in Android View for Banner and In-Feed placements with automatic 1000ms viewability tracking.
 */
class WekLoopAdView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0
) : FrameLayout(context, attrs, defStyleAttr) {

    private var scope: CoroutineScope? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var impressionRunnable: Runnable? = null
    private var impressionSent = false

    var onFill: ((WekLoopAdCreative) -> Unit)? = null
    var onNoFill: ((reason: String, shouldFallback: Boolean) -> Unit)? = null

    fun loadAd(
        adUnitId: String,
        darkMode: Boolean = true,
        country: String? = null,
        deviceId: String? = null
    ) {
        cancelTimers()
        impressionSent = false
        scope?.cancel()
        val jobScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        scope = jobScope

        jobScope.launch {
            when (val result = WekLoopAdsSdk.requestAd(adUnitId, country, deviceId)) {
                is WekLoopAdRequestResult.NoFill -> {
                    removeAllViews()
                    visibility = GONE
                    onNoFill?.invoke(result.reason, result.shouldFallback)
                }
                is WekLoopAdRequestResult.Filled -> {
                    visibility = VISIBLE
                    renderCreative(result.creative, darkMode, deviceId)
                    onFill?.invoke(result.creative)
                    scheduleImpression(result.creative, deviceId)
                }
            }
        }
    }

    private fun renderCreative(creative: WekLoopAdCreative, darkMode: Boolean, deviceId: String?) {
        removeAllViews()
        val bg = GradientDrawable().apply {
            cornerRadius = dp(12).toFloat()
            setColor(if (darkMode) Color.parseColor("#0B0F14") else Color.WHITE)
            setStroke(dp(1), if (darkMode) Color.parseColor("#22FFFFFF") else Color.parseColor("#E2E8F0"))
        }

        val container = LinearLayout(context).apply {
            orientation = if (creative.format == WekLoopAdFormat.IN_FEED) {
                LinearLayout.VERTICAL
            } else {
                LinearLayout.HORIZONTAL
            }
            gravity = Gravity.CENTER_VERTICAL
            background = bg
            setPadding(dp(12), dp(10), dp(12), dp(10))
        }

        val textCol = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                if (creative.format == WekLoopAdFormat.IN_FEED) LayoutParams.MATCH_PARENT else 0,
                LayoutParams.WRAP_CONTENT,
                if (creative.format == WekLoopAdFormat.IN_FEED) 0f else 1f
            )
        }

        val badge = TextView(context).apply {
            text = if (creative.isTestMode) {
                "TEST AD · WEKLOOP ADS"
            } else {
                "SPONSORED · ${creative.advertiserName.uppercase()}"
            }
            setTextColor(Color.parseColor("#16C765"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 9.5f)
            typeface = Typeface.DEFAULT_BOLD
        }
        val title = TextView(context).apply {
            text = creative.headline ?: creative.advertiserName
            setTextColor(if (darkMode) Color.parseColor("#F8FAFC") else Color.parseColor("#0F172A"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
            typeface = Typeface.DEFAULT_BOLD
            maxLines = 1
        }
        val caption = TextView(context).apply {
            text = creative.caption
            setTextColor(if (darkMode) Color.parseColor("#94A3B8") else Color.parseColor("#475569"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            maxLines = if (creative.format == WekLoopAdFormat.IN_FEED) 2 else 1
        }

        textCol.addView(badge)
        textCol.addView(title)
        textCol.addView(caption)
        container.addView(textCol)

        val cta = Button(context).apply {
            text = creative.ctaLabel
            isAllCaps = false
            setTextColor(Color.parseColor("#06130B"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                cornerRadius = dp(8).toFloat()
                setColor(Color.parseColor("#16C765"))
            }
            setPadding(dp(14), dp(8), dp(14), dp(8))
            setOnClickListener {
                scope?.launch {
                    WekLoopAdsSdk.recordClick(creative.eventToken, deviceId)
                }
                val uri = WekLoopAdsSdk.sanitizeDestinationUri(creative.destinationUrl) ?: return@setOnClickListener
                val action = if (uri.scheme?.lowercase() == "tel") Intent.ACTION_DIAL else Intent.ACTION_VIEW
                val intent = Intent(action, uri).apply {
                    if (context !is Activity) addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                runCatching { context.startActivity(intent) }
            }
        }
        container.addView(
            cta,
            LinearLayout.LayoutParams(
                if (creative.format == WekLoopAdFormat.IN_FEED) LayoutParams.MATCH_PARENT else LayoutParams.WRAP_CONTENT,
                LayoutParams.WRAP_CONTENT
            ).apply {
                if (creative.format == WekLoopAdFormat.IN_FEED) topMargin = dp(10) else leftMargin = dp(10)
            }
        )

        addView(container, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))
    }

    private fun isViewable(): Boolean {
        if (!isAttachedToWindow || !isShown || !hasWindowFocus() || alpha < 0.5f || width <= 0 || height <= 0) {
            return false
        }
        val visibleRect = Rect()
        if (!getGlobalVisibleRect(visibleRect)) return false
        val totalArea = width.toLong() * height.toLong()
        val visibleArea = visibleRect.width().toLong() * visibleRect.height().toLong()
        return totalArea > 0L && (visibleArea * 2L) >= totalArea
    }

    private fun scheduleImpression(creative: WekLoopAdCreative, deviceId: String?) {
        val minMs = if (
            creative.format == WekLoopAdFormat.FULL_SCREEN ||
            creative.format == WekLoopAdFormat.REWARDED
        ) 1500 else 1000

        val runnable = Runnable {
            if (!impressionSent && isViewable()) {
                impressionSent = true
                scope?.launch {
                    WekLoopAdsSdk.recordImpression(creative.eventToken, minMs, deviceId)
                }
            }
        }
        impressionRunnable = runnable
        mainHandler.postDelayed(runnable, minMs.toLong())
    }

    private fun cancelTimers() {
        impressionRunnable?.let { mainHandler.removeCallbacks(it) }
        impressionRunnable = null
    }

    override fun onDetachedFromWindow() {
        cancelTimers()
        scope?.cancel()
        scope = null
        super.onDetachedFromWindow()
    }

    private fun dp(value: Int): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            resources.displayMetrics
        ).toInt()
    }
}
