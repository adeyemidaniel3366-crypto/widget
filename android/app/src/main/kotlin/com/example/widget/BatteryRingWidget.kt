package com.example.widget

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.BatteryManager
import android.os.Build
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
 * Colours come from resolveGlancePalette, like every other widget.
 * Translucent is a see-through fill: Glance/RemoteViews cannot blur.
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

internal data class BatteryReading(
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

internal fun readBattery(context: Context): BatteryReading {
    val intent = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
    val level = intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
    val scale = intent?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
    val percent = if (level >= 0 && scale > 0) (level * 100 / scale) else null
    val status = intent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
    val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
        status == BatteryManager.BATTERY_STATUS_FULL
    val manager = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
    val remainingMs = try {
        // Android 9 and later only; asking an older phone would crash.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            manager?.computeChargeTimeRemaining() ?: -1L
        } else {
            -1L
        }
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
            val config = WidgetBaseConfig.parse(
                state.preferences.getString("battery_config", null),
            )
            BatteryContent(reading, config)
        }
    }

    @Composable
    private fun BatteryContent(reading: BatteryReading, config: WidgetBaseConfig) {
        val context = LocalContext.current
        val palette = resolveGlancePalette(config, context)
        val showRemaining = config.content.optBoolean("showRemaining", true)
        val showCharging = config.content.optBoolean("showCharging", true)
        val wide = LocalSize.current.width > 180.dp
        val tall = LocalSize.current.height > 180.dp

        Box(
            modifier = GlanceModifier
                .fillMaxSize()
                .background(palette.frame)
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
                    Ring(reading, palette)
                    Spacer(GlanceModifier.width(16.dp))
                    Column {
                        Text(
                            reading.status,
                            style = TextStyle(
                                color = palette.fg,
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Bold,
                            ),
                        )
                        if (showRemaining && reading.remaining != null) {
                            Spacer(GlanceModifier.height(4.dp))
                            Text(
                                reading.remaining!!,
                                style = TextStyle(
                                    color = palette.muted,
                                    fontSize = 14.sp,
                                ),
                            )
                        }
                        if (showCharging && reading.charging) {
                            Spacer(GlanceModifier.height(4.dp))
                            Text(
                                "Charging now",
                                style = TextStyle(
                                    color = ColorProvider(day = palette.accent, night = palette.accent),
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.Bold,
                                ),
                            )
                        }
                    }
                }
            } else {
                Ring(reading, palette)
            }
        }
    }

    @Composable
    private fun Ring(reading: BatteryReading, palette: GlancePalette) {
        Box(contentAlignment = Alignment.Center) {
            Image(
                provider = ImageProvider(
                    ringBitmap(reading.level, palette.accent, palette.accent.copy(alpha = 0.24f)),
                ),
                contentDescription = "Battery ${reading.level ?: "unknown"} percent, ${reading.status}",
                modifier = GlanceModifier.size(96.dp),
            )
            Text(
                reading.level?.let { "$it%" } ?: "—",
                style = TextStyle(
                    color = palette.fg,
                    fontSize = 22.sp,
                    fontWeight = FontWeight.Bold,
                ),
            )
        }
    }
}

// Note: ACTION_BATTERY_CHANGED cannot be received via manifest, hence
// the sticky-intent read on every update + power connect/disconnect events.
