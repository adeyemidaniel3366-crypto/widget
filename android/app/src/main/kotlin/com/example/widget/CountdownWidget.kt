package com.example.widget

import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceModifier
import androidx.glance.appwidget.LinearProgressIndicator
import androidx.glance.appwidget.cornerRadius
import androidx.glance.color.ColorProvider
import androidx.glance.layout.Alignment
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import java.time.LocalDate
import java.time.temporal.ChronoUnit

class CountdownWidget : CatalogWidget("countdown") {
    override val padding = 16.dp
    override val alignment = Alignment.CenterStart

    @Composable
    override fun Body(f: Face) {
        val palette = f.palette
        val today = LocalDate.now()
        val rawTarget = f.content.optString("target", "").take(10)
        var target = try {
            if (rawTarget.isNotEmpty()) LocalDate.parse(rawTarget) else today.plusDays(36)
        } catch (_: Exception) {
            today.plusDays(36)
        }
        val repeatYearly = f.content.optBoolean("repeatYearly", false)
        if (repeatYearly && target.isBefore(today)) {
            target = target.withYear(today.year)
            if (target.isBefore(today)) target = target.withYear(today.year + 1)
        }

        val daysLeft = ChronoUnit.DAYS.between(today, target).coerceAtLeast(0)
        // How much of the wait is over, when there is a start date.
        val start = try {
            LocalDate.parse(f.content.optString("start", "").take(10))
        } catch (_: Exception) {
            null
        }
        val progress = start?.takeIf { it.isBefore(target) }?.let {
            val passed = ChronoUnit.DAYS.between(it, today) / ChronoUnit.DAYS.between(it, target).toFloat()
            passed.coerceIn(0.04f, 1f)
        }
        val title = f.content.optString("title", "Countdown").ifBlank { "Countdown" }

        if (!f.wide) {
            Column {
                Text(
                    if (daysLeft == 0L) "🎉" else "$daysLeft",
                    style = TextStyle(
                        color = ColorProvider(day = palette.accent, night = palette.accent),
                        fontSize = 36.sp,
                        fontWeight = FontWeight.Bold,
                    ),
                )
                Text(
                    if (daysLeft == 0L) "It's here!" else if (daysLeft == 1L) "day left" else "days left",
                    style = TextStyle(color = palette.muted, fontSize = 12.sp, fontWeight = FontWeight.Medium),
                )
                Spacer(GlanceModifier.height(6.dp))
                Text(
                    title,
                    style = TextStyle(color = palette.fg, fontSize = 14.sp, fontWeight = FontWeight.Bold),
                    maxLines = 2,
                )
                Progress(progress, palette)
            }
        } else {
            Column {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        if (daysLeft == 0L) "🎉" else "$daysLeft",
                        style = TextStyle(
                            color = ColorProvider(day = palette.accent, night = palette.accent),
                            fontSize = 44.sp,
                            fontWeight = FontWeight.Bold,
                        ),
                    )
                    Spacer(GlanceModifier.width(16.dp))
                    Column {
                        Text(
                            if (daysLeft == 0L) "It's here!" else if (daysLeft == 1L) "1 day to go" else "$daysLeft days to go",
                            style = TextStyle(color = palette.fg, fontSize = 18.sp, fontWeight = FontWeight.Bold),
                            maxLines = 1,
                        )
                        Text(
                            title,
                            style = TextStyle(color = palette.muted, fontSize = 14.sp, fontWeight = FontWeight.Medium),
                            maxLines = 1,
                        )
                        Text(
                            target.toString(),
                            style = TextStyle(color = palette.muted, fontSize = 11.sp),
                        )
                    }
                }
                Progress(progress, palette)
            }
        }
    }

    @Composable
    private fun Progress(fraction: Float?, palette: GlancePalette) {
        if (fraction == null) return
        Spacer(GlanceModifier.height(10.dp))
        LinearProgressIndicator(
            progress = fraction,
            modifier = GlanceModifier.fillMaxWidth().height(8.dp).cornerRadius(4.dp),
            color = ColorProvider(day = palette.accent, night = palette.accent),
            backgroundColor = palette.tint,
        )
    }
}
