package com.example.widget

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.BatteryManager
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.updateAll
import androidx.glance.background
import androidx.glance.color.ColorProvider
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import org.json.JSONObject

/**
 * Battery Ring home-screen widget (Jetpack Glance).
 *
 * Data: battery level/charging read fresh from BatteryManager on every
 * update — no polling loop. Android refreshes at most every 30 minutes
 * (updatePeriodMillis floor); power connect/disconnect and boot trigger
 * an immediate redraw via the receiver, and saving in the editor pushes
 * a new config snapshot through home_widget.
 *
 * Config: JSON snapshot written by Dart (BatteryWidgetBridge) under
 * "battery_config": mode, accent, opacity, cornerRadius, content flags.
 * Translucent mode is simulated with a tinted translucent fill + border
 * colour choice — Glance/RemoteViews cannot backdrop-blur.
 */
class BatteryRingWidgetReceiver : HomeWidgetGlanceWidgetReceiver<BatteryRingWidget>() {
    override val glanceAppWidget = BatteryRingWidget()

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_POWER_CONNECTED,
            Intent.ACTION_POWER_DISCONNECTED,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                // Redraw with fresh battery state. Standard widget
                // receivers survive reboot; this just refreshes values.
                CoroutineScope(Dispatchers.Default).launch {
                    BatteryRingWidget().updateAll(context)
                }
            }
        }
    }
}

private data class BatteryConfig(
    val mode: String = "system",
    val accent: Long = 0xFFF0A202,
    val background: Long? = null,
    val opacity: Float = 1f,
    val cornerRadius: Float = 28f,
    val showRemaining: Boolean = true,
    val showCharging: Boolean = true,
) {
    companion object {
        fun parse(raw: String?): BatteryConfig {
            if (raw.isNullOrBlank()) return BatteryConfig()
            return try {
                val json = JSONObject(raw)
                val content = json.optJSONObject("content")
                BatteryConfig(
                    mode = json.optString("mode", "system"),
                    accent = json.optLong("accent", 0xFFF0A202),
                    background = if (json.has("background")) {
                        json.optLong("background")
                    } else {
                        null
                    },
                    opacity = json.optDouble("opacity", 1.0).toFloat().coerceIn(0.4f, 1f),
                    cornerRadius = json.optDouble("cornerRadius", 28.0).toFloat().coerceIn(0f, 40f),
                    showRemaining = content?.optBoolean("showRemaining", true) ?: true,
                    showCharging = content?.optBoolean("showCharging", true) ?: true,
                )
            } catch (_: Exception) {
                BatteryConfig()
            }
        }
    }
}

private data class BatteryReading(
    val level: Int?,
    val charging: Boolean,
    val full: Boolean,
    val minutesRemaining: Int?,
) {
    val status: String
        get() = when {
            level == null -> "Battery unknown"
            full || (level == 100 && charging) -> "Fully charged"
            charging -> "Charging"
            level <= 20 -> "Low battery"
            else -> "On battery"
        }

    val remaining: String?
        get() {
            val m = minutesRemaining ?: return null
            if (m <= 0) return null
            val h = m / 60
            val r = m % 60
            val span = if (h == 0) "${r}m" else if (r == 0) "${h}h" else "${h}h ${r}m"
            return if (charging) "$span to full" else "$span left"
        }
}

// Preview flips text by WCAG luminance > 0.45; this weighted sum is
// the RemoteViews-safe approximation (no backdrop/colour-space APIs).
private fun isLight(color: Color): Boolean =
    0.2126f * color.red + 0.7152f * color.green + 0.0722f * color.blue > 0.45f

private fun readBattery(context: Context): BatteryReading {
    val intent = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
    val level = intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
    val scale = intent?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
    val percent = if (level >= 0 && scale > 0) (level * 100 / scale) else null
    val status = intent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
    val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
        status == BatteryManager.BATTERY_STATUS_FULL
    val manager = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
    val remainingMs = try {
        manager?.computeChargeTimeRemaining() ?: -1L
    } catch (_: Exception) {
        -1L
    }
    return BatteryReading(
        level = percent,
        charging = charging,
        full = status == BatteryManager.BATTERY_STATUS_FULL,
        minutesRemaining = if (remainingMs > 0) (remainingMs / 60000).toInt() else null,
    )
}

private fun ringBitmap(percent: Int?, accent: Color, track: Color): Bitmap {
    val size = 288
    val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap)
    val stroke = 34f
    val rect = RectF(stroke, stroke, size - stroke, size - stroke)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = stroke
        strokeCap = Paint.Cap.ROUND
    }
    paint.color = android.graphics.Color.argb(
        (track.alpha * 255).toInt(), (track.red * 255).toInt(),
        (track.green * 255).toInt(), (track.blue * 255).toInt(),
    )
    canvas.drawArc(rect, 0f, 360f, false, paint)
    val fraction = ((percent ?: 0).coerceIn(0, 100)) / 100f
    paint.color = android.graphics.Color.argb(
        (accent.alpha * 255).toInt(), (accent.red * 255).toInt(),
        (accent.green * 255).toInt(), (accent.blue * 255).toInt(),
    )
    canvas.drawArc(rect, -90f, 360f * fraction, false, paint)
    return bitmap
}

class BatteryRingWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = HomeWidgetGlanceStateDefinition()

    override val sizeMode: SizeMode = SizeMode.Responsive(
        setOf(DpSize(120.dp, 120.dp), DpSize(240.dp, 120.dp), DpSize(240.dp, 240.dp)),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val reading = readBattery(context)
        provideContent {
            val state = currentState<HomeWidgetGlanceState>()
            val config = BatteryConfig.parse(
                state.preferences.getString("battery_config", null),
            )
            BatteryContent(reading, config)
        }
    }

    @Composable
    private fun BatteryContent(reading: BatteryReading, config: BatteryConfig) {
        val context = LocalContext.current
        val accent = Color(config.accent)
        val customBackground = config.background?.let { Color(it) }
        val background = customBackground ?: when (config.mode) {
            "white" -> Color.White
            "oled" -> Color.Black
            "translucent" -> accent.copy(alpha = 0.35f * config.opacity + 0.2f)
            else -> accent.copy(alpha = 0.16f)
        }
        val backgroundWithOpacity = background.copy(alpha = background.alpha * config.opacity)
        val dark = config.mode == "oled"
        val foreground = when {
            customBackground != null ->
                if (isLight(customBackground)) Color(0xFF1C1B19) else Color(0xFFF4F1EA)
            dark -> Color.White
            else -> Color(0xFF1B1B1F)
        }
        val wide = LocalSize.current.width > 180.dp
        val tall = LocalSize.current.height > 180.dp

        Box(
            modifier = GlanceModifier
                .fillMaxSize()
                .background(ColorProvider(day = backgroundWithOpacity, night = backgroundWithOpacity))
                .cornerRadius(config.cornerRadius.dp)
                .clickable(
                    actionStartActivity(
                        Intent(context, MainActivity::class.java).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        },
                    ),
                )
                .padding(16.dp),
            contentAlignment = Alignment.Center,
        ) {
            if (wide || tall) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Ring(reading, accent, foreground)
                    Spacer(GlanceModifier.width(16.dp))
                    Column {
                        Text(
                            reading.status,
                            style = TextStyle(
                                color = ColorProvider(day = foreground, night = foreground),
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Bold,
                            ),
                        )
                        if (config.showRemaining && reading.remaining != null) {
                            Spacer(GlanceModifier.height(4.dp))
                            Text(
                                reading.remaining!!,
                                style = TextStyle(
                                    color = ColorProvider(
                                        day = foreground.copy(alpha = 0.75f),
                                        night = foreground.copy(alpha = 0.75f),
                                    ),
                                    fontSize = 14.sp,
                                ),
                            )
                        }
                        if (config.showCharging && reading.charging) {
                            Spacer(GlanceModifier.height(4.dp))
                            Text(
                                "Charging now",
                                style = TextStyle(
                                    color = ColorProvider(day = accent, night = accent),
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.Bold,
                                ),
                            )
                        }
                    }
                }
            } else {
                Ring(reading, accent, foreground)
            }
        }
    }

    @Composable
    private fun Ring(reading: BatteryReading, accent: Color, foreground: Color) {
        Box(contentAlignment = Alignment.Center) {
            Image(
                provider = ImageProvider(
                    ringBitmap(reading.level, accent, foreground.copy(alpha = 0.15f)),
                ),
                contentDescription = "Battery ${reading.level ?: "unknown"} percent, ${reading.status}",
                modifier = GlanceModifier.size(96.dp),
            )
            Text(
                reading.level?.let { "$it%" } ?: "—",
                style = TextStyle(
                    color = ColorProvider(day = foreground, night = foreground),
                    fontSize = 22.sp,
                    fontWeight = FontWeight.Bold,
                ),
            )
        }
    }
}

// Note: ACTION_BATTERY_CHANGED cannot be received via manifest, hence
// the sticky-intent read on every update + power connect/disconnect events.
