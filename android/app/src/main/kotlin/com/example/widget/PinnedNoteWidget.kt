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
 * holding the cream paper note face from widget_faces.dart.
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

private data class PinnedNoteConfig(
    val mode: String = "system",
    val background: Long? = null,
    val opacity: Float = 1f,
    val cornerRadius: Float = 28f,
    val title: String = "NOTE",
    val body: String = "",
) {
    companion object {
        fun parse(raw: String?): PinnedNoteConfig {
            if (raw.isNullOrBlank()) return PinnedNoteConfig()
            return try {
                val json = JSONObject(raw)
                val content = json.optJSONObject("content")
                PinnedNoteConfig(
                    mode = json.optString("mode", "system"),
                    background = if (json.has("background")) {
                        json.optLong("background")
                    } else {
                        null
                    },
                    opacity = json.optDouble("opacity", 1.0).toFloat().coerceIn(0.4f, 1f),
                    cornerRadius = json.optDouble("cornerRadius", 28.0).toFloat().coerceIn(0f, 40f),
                    title = content?.optString("title", "NOTE") ?: "NOTE",
                    body = content?.optString("body", "") ?: "",
                )
            } catch (_: Exception) {
                PinnedNoteConfig()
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
            val config = PinnedNoteConfig.parse(
                state.preferences.getString("pinned_note_config", null),
            )
            PinnedNoteContent(config)
        }
    }

    @Composable
    private fun PinnedNoteContent(config: PinnedNoteConfig) {
        val context = LocalContext.current
        // Frame palette mirrors WidgetPreview._palette in Dart.
        val custom = config.background?.let { Color(it) }
        val frameDay = custom ?: when (config.mode) {
            "oled" -> Color(0xFF0E0F12)
            "translucent" -> Color(0xCC14161A)
            else -> Color.White
        }
        val frameNight = custom ?: when (config.mode) {
            "white" -> Color.White
            "translucent" -> Color(0xCC14161A)
            else -> Color(0xFF0E0F12)
        }
        val frame = ColorProvider(
            day = frameDay.copy(alpha = frameDay.alpha * config.opacity),
            night = frameNight.copy(alpha = frameNight.alpha * config.opacity),
        )

        val size = LocalSize.current
        val tall = size.height > 180.dp
        val title = config.title.ifBlank { "NOTE" }.uppercase()
        val body = config.body.ifBlank { "Tap to add your note" }

        Box(
            modifier = GlanceModifier
                .fillMaxSize()
                .background(frame)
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
            // The cream paper face from widget_faces.dart (_pinnedNote).
            Box(
                modifier = GlanceModifier
                    .fillMaxSize()
                    .background(Color(0xFFF6E7C1))
                    .cornerRadius(16.dp)
                    .padding(horizontal = 14.dp, vertical = 10.dp),
                contentAlignment = Alignment.CenterStart,
            ) {
                Column {
                    Text(
                        title,
                        style = TextStyle(
                            color = ColorProvider(day = Color(0xFF8A6232), night = Color(0xFF8A6232)),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold,
                        ),
                        maxLines = 1,
                    )
                    Spacer(GlanceModifier.height(4.dp))
                    Text(
                        body,
                        style = TextStyle(
                            color = ColorProvider(day = Color(0xFF3A2A16), night = Color(0xFF3A2A16)),
                            fontSize = if (tall) 18.sp else 16.sp,
                            fontWeight = FontWeight.Bold,
                        ),
                        maxLines = if (tall) 6 else 4,
                    )
                }
            }
        }
    }
}
