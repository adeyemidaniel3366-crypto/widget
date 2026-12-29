package com.example.widget

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.glance.color.ColorProvider
import org.json.JSONObject

internal data class WidgetBaseConfig(
    val mode: String = "oled",
    val accent: Long = 0xFFF0A202L,
    val background: Long? = null,
    val opacity: Float = 1f,
    val cornerRadius: Float = 28f,
    val content: JSONObject = JSONObject(),
) {
    companion object {
        fun parse(raw: String?): WidgetBaseConfig {
            if (raw.isNullOrBlank()) return WidgetBaseConfig()
            return try {
                val json = JSONObject(raw)
                WidgetBaseConfig(
                    mode = json.optString("mode", "oled"),
                    accent = json.optLong("accent", 0xFFF0A202L),
                    background = if (json.has("background")) json.optLong("background") else null,
                    opacity = json.optDouble("opacity", 1.0).toFloat().coerceIn(0.4f, 1f),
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
)

internal fun resolveGlancePalette(config: WidgetBaseConfig): GlancePalette {
    val custom = config.background?.let { Color(it) }
    val dayBg = custom ?: when (config.mode) {
        "oled" -> Color(0xFF0E0F12)
        "translucent" -> Color(0xCC14161A)
        else -> Color.White
    }
    val nightBg = custom ?: when (config.mode) {
        "white" -> Color.White
        "translucent" -> Color(0xCC14161A)
        else -> Color(0xFF0E0F12)
    }

    val dayOnLight = dayBg.luminance() > 0.194f
    val nightOnLight = nightBg.luminance() > 0.194f
    val dayFg = if (dayOnLight) Color(0xFF1C1B19) else Color(0xFFF4F1EA)
    val nightFg = if (nightOnLight) Color(0xFF1C1B19) else Color(0xFFF4F1EA)

    val isTranslucent = config.background == null && config.mode == "translucent"
    val effectiveOpacity = if (isTranslucent) {
        (config.opacity * 0.62f).coerceIn(0.28f, 0.76f)
    } else {
        config.opacity
    }

    return GlancePalette(
        frame = ColorProvider(
            day = dayBg.copy(alpha = effectiveOpacity),
            night = nightBg.copy(alpha = effectiveOpacity),
        ),
        fg = ColorProvider(day = dayFg, night = nightFg),
        muted = ColorProvider(
            day = dayFg.copy(alpha = 0.68f),
            night = nightFg.copy(alpha = 0.68f),
        ),
        accent = Color(config.accent),
    )
}
