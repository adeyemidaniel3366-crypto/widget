package com.example.widget

import android.content.Context
import android.content.Intent
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.LocalContext
import androidx.glance.GlanceModifier
import androidx.glance.action.ActionParameters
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
import androidx.glance.layout.width
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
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
import java.time.LocalDate

class HabitStreakWidgetReceiver : HomeWidgetGlanceWidgetReceiver<HabitStreakWidget>() {
    override val glanceAppWidget = HabitStreakWidget()

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_DATE_CHANGED -> {
                CoroutineScope(Dispatchers.Default).launch {
                    HabitStreakWidget().updateAll(context)
                }
            }
        }
    }
}

class ToggleHabitCheckinAction : ActionCallback {
    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters,
    ) {
        val prefs = HomeWidgetPlugin.getData(context)
        val raw = prefs.getString("habit_streak_config", null)
            ?: JSONObject(mapOf("widgetId" to "habit_streak", "content" to JSONObject())).toString()
        try {
            val json = JSONObject(raw)
            val content = json.optJSONObject("content") ?: JSONObject().also { json.put("content", it) }
            val arr = content.optJSONArray("checkins") ?: JSONArray()
            val today = LocalDate.now().toString()
            val next = JSONArray()
            var removed = false
            for (i in 0 until arr.length()) {
                val d = arr.optString(i)
                if (d == today) {
                    removed = true
                } else if (d.isNotEmpty()) {
                    next.put(d)
                }
            }
            if (!removed) next.put(today)
            content.put("checkins", next)
            json.put("touched", true)
            prefs.edit().putString("habit_streak_config", json.toString()).apply()
            HabitStreakWidget().updateAll(context)
        } catch (_: Exception) {}
    }
}

class HabitStreakWidget : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = HomeWidgetGlanceStateDefinition()

    override val sizeMode: SizeMode = SizeMode.Responsive(
        setOf(DpSize(120.dp, 120.dp), DpSize(240.dp, 120.dp), DpSize(240.dp, 240.dp)),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            val state = currentState<HomeWidgetGlanceState>()
            val config = WidgetBaseConfig.parse(
                state.preferences.getString("habit_streak_config", null),
            )
            HabitContent(config)
        }
    }

    @Composable
    private fun HabitContent(config: WidgetBaseConfig) {
        val context = LocalContext.current
        val palette = resolveGlancePalette(config, context)
        val arr = config.content.optJSONArray("checkins") ?: JSONArray()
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
        val habitName = config.content.optString("name", "Habit").ifBlank { "Habit" }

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
                            .clickable(actionRunCallback<ToggleHabitCheckinAction>())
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
}
