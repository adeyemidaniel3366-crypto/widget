package com.example.widget

import android.content.Context
import android.content.Intent
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.LinearProgressIndicator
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
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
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
import java.time.LocalDate
import java.time.temporal.ChronoUnit

class CountdownWidgetReceiver : HomeWidgetGlanceWidgetReceiver<CountdownWidget>() {
    override val glanceAppWidget = CountdownWidget()

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_DATE_CHANGED -> {
                CoroutineScope(Dispatchers.Default).launch {
                    CountdownWidget().updateAll(context)
                }
            }
        }
    }
}

class CountdownWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = HomeWidgetGlanceStateDefinition()

    override val sizeMode: SizeMode = SizeMode.Responsive(
        setOf(DpSize(120.dp, 120.dp), DpSize(240.dp, 120.dp), DpSize(240.dp, 240.dp)),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            val state = currentState<HomeWidgetGlanceState>()
            val config = WidgetBaseConfig.parse(
                state.preferences.getString("countdown_config", null),
            )
            CountdownContent(config)
        }
    }

    @Composable
    private fun CountdownContent(config: WidgetBaseConfig) {
        val context = LocalContext.current
        val palette = resolveGlancePalette(config, context)
        val today = LocalDate.now()
        val rawTarget = config.content.optString("target", "").take(10)
        var target = try {
            if (rawTarget.isNotEmpty()) LocalDate.parse(rawTarget) else today.plusDays(36)
        } catch (_: Exception) {
            today.plusDays(36)
        }
        val repeatYearly = config.content.optBoolean("repeatYearly", false)
        if (repeatYearly && target.isBefore(today)) {
            target = target.withYear(today.year)
            if (target.isBefore(today)) target = target.withYear(today.year + 1)
        }

        val daysLeft = ChronoUnit.DAYS.between(today, target).coerceAtLeast(0)
        // How much of the wait is over, when there is a start date.
        val start = try {
            LocalDate.parse(config.content.optString("start", "").take(10))
        } catch (_: Exception) {
            null
        }
        val progress = start?.takeIf { it.isBefore(target) }?.let {
            val passed = ChronoUnit.DAYS.between(it, today) / ChronoUnit.DAYS.between(it, target).toFloat()
            passed.coerceIn(0.04f, 1f)
        }
        val title = config.content.optString("title", "Countdown").ifBlank { "Countdown" }
        val size = LocalSize.current
        val wide = size.width > 180.dp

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
            contentAlignment = Alignment.CenterStart,
        ) {
            if (!wide) {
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
