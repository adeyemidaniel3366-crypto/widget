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
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.text.FontFamily
import androidx.glance.text.FontStyle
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

class DailyQuoteWidgetReceiver : HomeWidgetGlanceWidgetReceiver<DailyQuoteWidget>() {
    override val glanceAppWidget = DailyQuoteWidget()

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_DATE_CHANGED -> {
                CoroutineScope(Dispatchers.Default).launch {
                    DailyQuoteWidget().updateAll(context)
                }
            }
        }
    }
}

private val kBundledQuotes = listOf(
    "Small steps, every day." to "Daily quote",
    "Done is better than perfect." to "Sheryl Sandberg",
    "The best time to start was yesterday. The next best is now." to "Proverb",
    "Focus is a matter of deciding what not to do." to "John Carmack",
    "How we spend our days is how we spend our lives." to "Annie Dillard",
    "Simplicity is the hardest feature to ship." to "Daily quote",
    "Make it work, make it right, make it fast." to "Kent Beck",
)

class DailyQuoteWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = HomeWidgetGlanceStateDefinition()

    override val sizeMode: SizeMode = SizeMode.Responsive(
        setOf(DpSize(120.dp, 120.dp), DpSize(240.dp, 120.dp), DpSize(240.dp, 240.dp)),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            val state = currentState<HomeWidgetGlanceState>()
            val config = WidgetBaseConfig.parse(
                state.preferences.getString("daily_quote_config", null),
            )
            DailyQuoteContent(config)
        }
    }

    @Composable
    private fun DailyQuoteContent(config: WidgetBaseConfig) {
        val context = LocalContext.current
        val palette = resolveGlancePalette(config, context)
        val custom = config.content.optString("quote", "").trim()
        val (quote, author) = if (custom.isNotEmpty()) {
            custom to config.content.optString("author", "You").ifBlank { "You" }
        } else {
            val days = ChronoUnit.DAYS.between(LocalDate.of(2020, 1, 1), LocalDate.now()).toInt()
            val offset = config.content.optInt("index", 0)
            val idx = ((days + offset) % kBundledQuotes.size + kBundledQuotes.size) % kBundledQuotes.size
            kBundledQuotes[idx]
        }

        val font = config.content.optString("style", "serif")
        val size = LocalSize.current
        val tall = size.height > 180.dp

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
            Column {
                Text(
                    "“",
                    style = TextStyle(
                        color = ColorProvider(
                            day = palette.accent.copy(alpha = 0.7f),
                            night = palette.accent.copy(alpha = 0.7f),
                        ),
                        fontSize = 26.sp,
                        fontWeight = FontWeight.Bold,
                    ),
                )
                Text(
                    quote,
                    style = TextStyle(
                        color = palette.fg,
                        fontSize = if (tall) 20.sp else 16.sp,
                        fontWeight = FontWeight.Bold,
                        fontStyle = if (font == "serif") FontStyle.Italic else FontStyle.Normal,
                        fontFamily = when (font) {
                            "sans" -> FontFamily.SansSerif
                            "mono" -> FontFamily.Monospace
                            else -> FontFamily.Serif
                        },
                    ),
                    maxLines = if (tall) 6 else 4,
                )
                Spacer(GlanceModifier.height(6.dp))
                Text(
                    "— $author",
                    style = TextStyle(color = palette.muted, fontSize = 12.sp, fontWeight = FontWeight.Medium),
                    maxLines = 1,
                )
            }
        }
    }
}
