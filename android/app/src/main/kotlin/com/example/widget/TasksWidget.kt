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
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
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
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextDecoration
import androidx.glance.text.TextStyle
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver
import es.antonborri.home_widget.HomeWidgetPlugin
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject

class TasksWidgetReceiver : HomeWidgetGlanceWidgetReceiver<TasksWidget>() {
    override val glanceAppWidget = TasksWidget()

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                CoroutineScope(Dispatchers.Default).launch {
                    TasksWidget().updateAll(context)
                }
            }
        }
    }
}

private val TaskIndexKey = ActionParameters.Key<Int>("task_index")

class ToggleTaskAction : ActionCallback {
    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters,
    ) {
        val index = parameters[TaskIndexKey] ?: return
        val prefs = HomeWidgetPlugin.getData(context)
        val raw = prefs.getString("tasks_config", null) ?: return
        try {
            val json = JSONObject(raw)
            val content = json.optJSONObject("content") ?: return
            val items = content.optJSONArray("items") ?: return
            if (index !in 0 until items.length()) return
            val item = items.optJSONObject(index) ?: return
            item.put("done", !item.optBoolean("done", false))
            json.put("touched", true)
            prefs.edit().putString("tasks_config", json.toString()).apply()
            TasksWidget().updateAll(context)
        } catch (_: Exception) {}
    }
}

class TasksWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = HomeWidgetGlanceStateDefinition()

    override val sizeMode: SizeMode = SizeMode.Responsive(
        setOf(DpSize(120.dp, 120.dp), DpSize(240.dp, 120.dp), DpSize(240.dp, 240.dp)),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            val state = currentState<HomeWidgetGlanceState>()
            val config = WidgetBaseConfig.parse(
                state.preferences.getString("tasks_config", null),
            )
            TasksContent(config)
        }
    }

    @Composable
    private fun TasksContent(config: WidgetBaseConfig) {
        val context = LocalContext.current
        val palette = resolveGlancePalette(config, context)
        val items = config.content.optJSONArray("items") ?: JSONArray()
        var doneCount = 0
        for (i in 0 until items.length()) {
            if (items.optJSONObject(i)?.optBoolean("done", false) == true) doneCount++
        }
        val size = LocalSize.current
        val maxItems = if (size.height > 180.dp) 7 else 3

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
            Column(modifier = GlanceModifier.fillMaxSize()) {
                Text(
                    "Tasks · $doneCount/${items.length()} done",
                    style = TextStyle(
                        color = palette.muted,
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Bold,
                    ),
                )
                Spacer(GlanceModifier.height(6.dp))
                val shown = minOf(items.length(), maxItems)
                for (i in 0 until shown) {
                    val item = items.optJSONObject(i) ?: continue
                    val done = item.optBoolean("done", false)
                    val text = item.optString("text", "")
                    Row(
                        modifier = GlanceModifier
                            .fillMaxWidth()
                            .clickable(
                                actionRunCallback<ToggleTaskAction>(
                                    actionParametersOf(TaskIndexKey to i),
                                ),
                            )
                            .padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Box(
                            modifier = GlanceModifier
                                .size(18.dp)
                                .cornerRadius(5.dp)
                                .background(
                                    if (done) {
                                        ColorProvider(day = palette.accent, night = palette.accent)
                                    } else {
                                        palette.muted
                                    },
                                ),
                            contentAlignment = Alignment.Center,
                        ) {
                            if (done) {
                                Text(
                                    "✓",
                                    style = TextStyle(
                                        color = palette.onAccent,
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.Bold,
                                    ),
                                )
                            }
                        }
                        Spacer(GlanceModifier.width(8.dp))
                        Text(
                            text,
                            style = TextStyle(
                                color = if (done) palette.muted else palette.fg,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Bold,
                                textDecoration = if (done) TextDecoration.LineThrough else TextDecoration.None,
                            ),
                            maxLines = 1,
                        )
                    }
                }
                if (items.length() > maxItems) {
                    Text(
                        "+${items.length() - maxItems} more",
                        style = TextStyle(color = palette.muted, fontSize = 11.sp),
                    )
                }
            }
        }
    }
}
