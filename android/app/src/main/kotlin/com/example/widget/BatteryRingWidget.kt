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
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.color.ColorProvider
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle

/**
 * Battery level and charging, read fresh on every update: no polling.
 * Android refreshes at most every 30 minutes; plugging the phone in or
 * out redraws at once (see [WidgetEvents]).
 */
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

class BatteryRingWidget : CatalogWidget("battery_ring") {
    override val padding = 16.dp

    @Composable
    override fun Body(f: Face) {
        val palette = f.palette
        val showRemaining = f.content.optBoolean("showRemaining", true)
        val showCharging = f.content.optBoolean("showCharging", true)
        val reading = readBattery(f.context)

        if (f.wide) {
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
