package com.example.widget

import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceModifier
import androidx.glance.color.ColorProvider
import androidx.glance.layout.Alignment
import androidx.glance.layout.Column
import androidx.glance.layout.Spacer
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.text.FontFamily
import androidx.glance.text.FontStyle
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import java.time.LocalDate
import java.time.temporal.ChronoUnit

private val kBundledQuotes = listOf(
    "Small steps, every day." to "Daily quote",
    "Done is better than perfect." to "Sheryl Sandberg",
    "The best time to start was yesterday. The next best is now." to "Proverb",
    "Focus is a matter of deciding what not to do." to "John Carmack",
    "How we spend our days is how we spend our lives." to "Annie Dillard",
    "Simplicity is the hardest feature to ship." to "Daily quote",
    "Make it work, make it right, make it fast." to "Kent Beck",
)

class DailyQuoteWidget : CatalogWidget("daily_quote") {
    override val padding = 16.dp
    override val alignment = Alignment.CenterStart

    @Composable
    override fun Body(f: Face) {
        val palette = f.palette
        val custom = f.content.optString("quote", "").trim()
        val (quote, author) = if (custom.isNotEmpty()) {
            custom to f.content.optString("author", "You").ifBlank { "You" }
        } else {
            val days = ChronoUnit.DAYS.between(LocalDate.of(2020, 1, 1), LocalDate.now()).toInt()
            val offset = f.content.optInt("index", 0)
            val idx = ((days + offset) % kBundledQuotes.size + kBundledQuotes.size) % kBundledQuotes.size
            kBundledQuotes[idx]
        }

        val font = f.content.optString("style", "serif")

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
                    fontSize = if (f.tall) 20.sp else 16.sp,
                    fontWeight = FontWeight.Bold,
                    fontStyle = if (font == "serif") FontStyle.Italic else FontStyle.Normal,
                    fontFamily = when (font) {
                        "sans" -> FontFamily.SansSerif
                        "mono" -> FontFamily.Monospace
                        else -> FontFamily.Serif
                    },
                ),
                maxLines = if (f.tall) 6 else 4,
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
