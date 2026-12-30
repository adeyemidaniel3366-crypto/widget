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
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import org.json.JSONArray
import java.time.LocalDate

private val HabitKey = ActionParameters.Key<String>("config")

class ToggleHabitCheckinAction : ActionCallback {
    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters,
    ) {
        editContent(context, parameters[HabitKey] ?: return) { content ->
            val today = LocalDate.now().toString()
            val days = content.optJSONArray("checkins").strings().filter { it.isNotEmpty() }
            content.put("checkins", JSONArray(if (today in days) days - today else days + today))
        }
        redraw(context, "habit_streak")
    }
}

class HabitStreakWidget : CatalogWidget("habit_streak") {
    override val padding = 16.dp
    override val alignment = Alignment.CenterStart

    @Composable
    override fun Body(f: Face) {
        val palette = f.palette
        val arr = f.content.optJSONArray("checkins") ?: JSONArray()
        val days = mutableSetOf<String>()
        for (i in 0 until arr.length()) {
            days.add(arr.optString(i))
        }
        val today = LocalDate.now()
        val checkedToday = days.contains(today.toString())
        var cursor = if (checkedToday) today else today.minusDays(1)
        var streak = 0
        while (days.contains(cursor.toString())) {
            streak++
            cursor = cursor.minusDays(1)
        }
        val habitName = f.content.optString("name", "Habit").ifBlank { "Habit" }

        Column(modifier = GlanceModifier.fillMaxWidth()) {
            Row(
                modifier = GlanceModifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    if (streak == 0) "Start today" else "$streak day streak",
                    style = TextStyle(
                        color = palette.fg,
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Bold,
                    ),
                    modifier = GlanceModifier.defaultWeight(),
                )
                Spacer(GlanceModifier.width(8.dp))
                Box(
                    modifier = GlanceModifier
                        .background(ColorProvider(day = palette.accent, night = palette.accent))
                        .cornerRadius(99.dp)
                        .clickable(actionRunCallback<ToggleHabitCheckinAction>(actionParametersOf(HabitKey to f.key)))
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                ) {
                    Text(
                        if (checkedToday) "Checked ✓" else "Check in",
                        style = TextStyle(
                            color = palette.onAccent,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                        ),
                    )
                }
            }
            Spacer(GlanceModifier.height(6.dp))
            Text(
                habitName,
                style = TextStyle(color = palette.muted, fontSize = 13.sp),
                maxLines = 1,
            )
        }
    }
}
