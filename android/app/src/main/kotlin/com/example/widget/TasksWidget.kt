package com.example.widget

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.action.clickable
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.cornerRadius
import androidx.glance.background
import androidx.glance.color.ColorProvider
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
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextDecoration
import androidx.glance.text.TextStyle
import org.json.JSONArray

private val TaskIndexKey = ActionParameters.Key<Int>("task_index")
private val TasksKey = ActionParameters.Key<String>("config")

class ToggleTaskAction : ActionCallback {
    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters,
    ) {
        val index = parameters[TaskIndexKey] ?: return
        editContent(context, parameters[TasksKey] ?: return) { content ->
            content.optJSONArray("items")?.optJSONObject(index)
                ?.let { it.put("done", !it.optBoolean("done", false)) }
        }
        redraw(context, "tasks")
    }
}

class TasksWidget : CatalogWidget("tasks") {
    override val alignment = Alignment.TopStart

    @Composable
    override fun Body(f: Face) {
        val palette = f.palette
        val items = f.content.optJSONArray("items") ?: JSONArray()
        var doneCount = 0
        for (i in 0 until items.length()) {
            if (items.optJSONObject(i)?.optBoolean("done", false) == true) doneCount++
        }
        val maxItems = if (f.tall) 7 else 3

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
                                actionParametersOf(TaskIndexKey to i, TasksKey to f.key),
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
