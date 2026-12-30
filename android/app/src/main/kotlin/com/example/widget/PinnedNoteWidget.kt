package com.example.widget

import android.content.Context
import android.content.Intent
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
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
 * Pinned Note home-screen widget (Jetpack Glance).
 *
 * Content-static sibling of the Battery Ring: the editor mirrors its
 * config snapshot (title/body plus appearance) through home_widget
 * under "pinned_note_config"; saving redraws the widget. No periodic
 * updates are needed (updatePeriodMillis = 0) — boot and app-replace
 * refresh the same saved snapshot.
 *
 * Appearance mirrors the Flutter preview: a mode frame (custom
 * background wins, exact White/OLED colours, translucent simulated
 * with a tinted fill — Glance/RemoteViews cannot backdrop-blur)
 * holding the paper note face from note_faces.dart.
 */
class PinnedNoteWidgetReceiver : HomeWidgetGlanceWidgetReceiver<PinnedNoteWidget>() {
    override val glanceAppWidget = PinnedNoteWidget()

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                CoroutineScope(Dispatchers.Default).launch {
                    PinnedNoteWidget().updateAll(context)
                }
            }
        }
    }
}

class PinnedNoteWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = HomeWidgetGlanceStateDefinition()

    override val sizeMode: SizeMode = SizeMode.Responsive(
        setOf(DpSize(120.dp, 120.dp), DpSize(240.dp, 120.dp), DpSize(240.dp, 240.dp)),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            val state = currentState<HomeWidgetGlanceState>()
            val config = WidgetBaseConfig.parse(
                state.preferences.getString("pinned_note_config", null),
            )
            PinnedNoteContent(config)
        }
    }

    @Composable
    private fun PinnedNoteContent(config: WidgetBaseConfig) {
        val context = LocalContext.current
        val palette = resolveGlancePalette(config, context)

        val size = LocalSize.current
        val tall = size.height > 180.dp
        val title = config.content.optString("title").ifBlank { "NOTE" }.uppercase()
        val body = config.content.optString("body").ifBlank { "Tap to add your note" }
        // The same papers and sizes as in note_faces.dart.
        val (paper, heading, ink) = when (config.content.optString("paper")) {
            "white" -> Triple(0xFFFFFFFF, 0xFF6B655B, 0xFF1C1B19)
            "kraft" -> Triple(0xFFE0C49A, 0xFF5D4220, 0xFF2D1E0C)
            "slate" -> Triple(0xFF242830, 0xFF9EA7B8, 0xFFF1F3F7)
            else -> Triple(0xFFF6E7C1, 0xFF8A6232, 0xFF3A2A16)
        }
        val (small, large) = when (config.content.optString("textSize")) {
            "small" -> 13 to 15
            "large" -> 20 to 24
            else -> 16 to 18
        }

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
                .padding(14.dp),
        ) {
            Box(
                modifier = GlanceModifier
                    .fillMaxSize()
                    .background(Color(paper))
                    .cornerRadius(16.dp)
                    .padding(horizontal = 14.dp, vertical = 10.dp),
                contentAlignment = Alignment.CenterStart,
            ) {
                Column {
                    Text(
                        title,
                        style = TextStyle(
                            color = ColorProvider(day = Color(heading), night = Color(heading)),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold,
                        ),
                        maxLines = 1,
                    )
                    Spacer(GlanceModifier.height(4.dp))
                    Text(
                        body,
                        style = TextStyle(
                            color = ColorProvider(day = Color(ink), night = Color(ink)),
                            fontSize = (if (tall) large else small).sp,
                            fontWeight = FontWeight.Bold,
                        ),
                        maxLines = if (tall) 6 else 4,
                    )
                }
            }
        }
    }
}
