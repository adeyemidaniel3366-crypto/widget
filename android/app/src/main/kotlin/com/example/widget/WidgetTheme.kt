package com.example.widget

import android.app.WallpaperManager
import android.content.Context
import android.os.Build
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.luminance
import androidx.glance.color.ColorProvider
import org.json.JSONObject

/** Matches kTranslucentWidgetOpacity in appearance.dart. */
private const val TRANSLUCENT_OPACITY = 0.3

internal data class WidgetBaseConfig(
    val widgetId: String = "",
    val mode: String = "translucent",
    val accent: Long = 0xFFF0A202L,
    val background: Long? = null,
    val opacity: Float = TRANSLUCENT_OPACITY.toFloat(),
    val cornerRadius: Float = 28f,
    val content: JSONObject = JSONObject(),
) {
    companion object {
        fun parse(raw: String?): WidgetBaseConfig {
            if (raw.isNullOrBlank()) return WidgetBaseConfig()
            return try {
                val json = JSONObject(raw)
                val mode = json.optString("mode", "translucent")
                val untouched = if (mode == "translucent") TRANSLUCENT_OPACITY else 1.0
                WidgetBaseConfig(
                    widgetId = json.optString("widgetId"),
                    mode = mode,
                    accent = json.optLong("accent", 0xFFF0A202L),
                    background = if (!json.isNull("background")) json.optLong("background") else null,
                    opacity = json.optDouble("opacity", untouched).toFloat().coerceIn(0f, 1f),
                    cornerRadius = json.optDouble("cornerRadius", 28.0).toFloat().coerceIn(0f, 40f),
                    content = json.optJSONObject("content") ?: JSONObject(),
                )
            } catch (_: Exception) {
                WidgetBaseConfig()
            }
        }
    }
}

internal data class GlancePalette(
    val frame: androidx.glance.unit.ColorProvider,
    val fg: androidx.glance.unit.ColorProvider,
    val muted: androidx.glance.unit.ColorProvider,
    val accent: Color,
    /** Text and ticks drawn on the accent colour. */
    val onAccent: androidx.glance.unit.ColorProvider,
    /** The accent as text: darkened on light widgets until readable. */
    val accentInk: androidx.glance.unit.ColorProvider,
    /** Faint panel or track behind something. */
    val tint: androidx.glance.unit.ColorProvider,
    /** Plain colours, for clocks, which Glance does not draw itself. */
    val fgDay: Color,
    val fgNight: Color,
)

private fun accentOn(accent: Color, fg: Color): Color {
    if (fg.luminance() > 0.5f) return accent
    var ink = accent
    repeat(12) {
        if (1.05f / (ink.luminance() + 0.05f) < 4.6f) ink = lerp(ink, Color.Black, 0.12f)
    }
    return ink
}

private fun inkOn(color: Color): Color =
    if (color.luminance() > 0.194f) Color(0xFF1C1B19) else Color(0xFFF4F1EA)

/**
 * The wallpaper's main colours need no permission. Text on a see-through
 * widget is dark or light depending on what shows through it.
 */
internal fun wallpaperColor(context: Context): Color? {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O_MR1) return null
    return try {
        WallpaperManager.getInstance(context)
            .getWallpaperColors(WallpaperManager.FLAG_SYSTEM)
            ?.primaryColor?.let { Color(it.toArgb()) }
    } catch (_: Exception) {
        null
    }
}

internal fun resolveGlancePalette(config: WidgetBaseConfig, context: Context): GlancePalette {
    val custom = config.background?.let { Color(it) }
    val dayBg = custom ?: when (config.mode) {
        "oled" -> Color(0xFF0E0F12)
        "translucent" -> Color(0xFF14161A)
        else -> Color.White
    }
    val nightBg = custom ?: when (config.mode) {
        "white" -> Color.White
        "translucent" -> Color(0xFF14161A)
        else -> Color(0xFF0E0F12)
    }

    val dayFrame = dayBg.copy(alpha = config.opacity)
    val nightFrame = nightBg.copy(alpha = config.opacity)
    val behind = if (config.opacity < 1f) {
        wallpaperColor(context) ?: Color(0xFF30343C)
    } else {
        Color.Black
    }
    val dayFg = inkOn(dayFrame.compositeOver(behind))
    val nightFg = inkOn(nightFrame.compositeOver(behind))
    val accent = Color(config.accent)
    val onAccent = inkOn(accent)

    return GlancePalette(
        frame = ColorProvider(day = dayFrame, night = nightFrame),
        fg = ColorProvider(day = dayFg, night = nightFg),
        muted = ColorProvider(
            day = dayFg.copy(alpha = 0.72f),
            night = nightFg.copy(alpha = 0.72f),
        ),
        accent = accent,
        onAccent = ColorProvider(day = onAccent, night = onAccent),
        accentInk = ColorProvider(day = accentOn(accent, dayFg), night = accentOn(accent, nightFg)),
        tint = ColorProvider(day = dayFg.copy(alpha = 0.1f), night = nightFg.copy(alpha = 0.1f)),
        fgDay = dayFg,
        fgNight = nightFg,
    )
}
