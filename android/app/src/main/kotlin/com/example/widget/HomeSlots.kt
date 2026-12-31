package com.example.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.Action
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.semantics.contentDescription
import androidx.glance.semantics.semantics
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.text.FontWeight
import androidx.glance.text.TextAlign
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver
import es.antonborri.home_widget.HomeWidgetPlugin
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

// Android's widget list offers three empty widgets, one per size. Each
// one placed is a slot: it stays blank until the user taps it and picks
// one of the app's widgets, which it then shows.

/** Every widget a slot can show, by catalogue id. */
internal val catalog: Map<String, CatalogWidget> = listOf(
    StackedClockWidget(),
    TodayGlanceWidget(),
    MonthCalendarWidget(),
    WeatherNowWidget(),
    BatteryRingWidget(),
    TasksWidget(),
    PinnedNoteWidget(),
    DailyQuoteWidget(),
    PhotoFrameWidget(),
    CountdownWidget(),
    QuickTogglesWidget(),
    HabitStreakWidget(),
    WorldClockWidget(),
    PomodoroWidget(),
    NowPlayingWidget(),
    FavouriteContactsWidget(),
    AppShortcutsWidget(),
    ExpenseSnapshotWidget(),
    StepsActivityWidget(),
    SunMoonWidget(),
    SearchBarWidget(),
    PhotoSlideshowWidget(),
    WaterTrackerWidget(),
    YearProgressWidget(),
    AgendaWidget(),
).associateBy { it.id }

/** Where the settings of a saved widget are kept, its copies included. */
internal fun configKey(instance: String) = "${instance}_config"

/** A catalogue widget with the settings it is shown with. */
internal class Shown(val widget: CatalogWidget, val instance: String, val config: WidgetBaseConfig) {
    val key: String get() = configKey(instance)
}

/** Which saved widget each placed one shows. The app writes these too. */
internal object Slots {
    val receivers: Map<String, Class<out SlotReceiver>> = mapOf(
        "2x2" to SmallWidgetReceiver::class.java,
        "4x2" to WideWidgetReceiver::class.java,
        "4x4" to LargeWidgetReceiver::class.java,
    )

    private fun key(slot: Int) = "slot_$slot"

    /** Null while the slot is blank. */
    fun shown(prefs: SharedPreferences, slot: Int): Shown? =
        prefs.getString(key(slot), null)?.let { find(prefs, it) }

    fun find(prefs: SharedPreferences, instance: String): Shown? {
        val config = WidgetBaseConfig.parse(prefs.getString(configKey(instance), null))
        // Only copies have an id of their own.
        val widget = catalog[config.widgetId] ?: catalog[instance] ?: return null
        return Shown(widget, instance, config)
    }

    fun fill(context: Context, slot: Int, instance: String) {
        HomeWidgetPlugin.getData(context).edit().putString(key(slot), instance).commit()
    }

    fun forget(context: Context, slots: IntArray) {
        val edit = HomeWidgetPlugin.getData(context).edit()
        for (slot in slots) edit.remove(key(slot))
        edit.commit()
    }

    /** A new phone gives restored widgets new numbers. */
    fun renumber(context: Context, old: IntArray, new: IntArray) {
        val prefs = HomeWidgetPlugin.getData(context)
        val instances = old.map { prefs.getString(key(it), null) }
        forget(context, old)
        instances.forEachIndexed { i, it -> if (it != null) fill(context, new[i], it) }
    }

    fun size(context: Context, slot: Int): String {
        val provider = AppWidgetManager.getInstance(context).getAppWidgetInfo(slot)?.provider
        return receivers.entries.firstOrNull { it.value.name == provider?.className }?.key ?: "4x2"
    }

    /** Everything that is on the home screen now. */
    fun placed(context: Context): List<Shown> {
        val prefs = HomeWidgetPlugin.getData(context)
        val manager = AppWidgetManager.getInstance(context)
        return receivers.values
            .flatMap { manager.getAppWidgetIds(ComponentName(context, it)).toList() }
            .mapNotNull { shown(prefs, it) }
    }

    /**
     * Asks the launcher for a new widget of [size] that shows
     * [instance]. False when the launcher cannot be asked.
     */
    fun pin(context: Context, size: String, instance: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(context)
        val receiver = receivers[size] ?: return false
        if (!manager.isRequestPinAppWidgetSupported) return false
        // Android adds the new widget's number to this once it is placed.
        val mutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        val placed = PendingIntent.getBroadcast(
            context,
            instance.hashCode(),
            Intent(context, WidgetEvents::class.java).setAction(WidgetEvents.PLACED)
                .putExtra(EXTRA_INSTANCE, instance),
            PendingIntent.FLAG_UPDATE_CURRENT or mutable,
        )
        return manager.requestPinAppWidget(ComponentName(context, receiver), null, placed)
    }

    /** Opens the app at this slot: to fill it, or to change what it shows. */
    fun intent(context: Context, slot: Int, size: String, instance: String?): Intent =
        Intent(context, MainActivity::class.java)
            .setAction(ACTION_OPEN)
            .putExtra(EXTRA_SLOT, slot)
            .putExtra(EXTRA_SIZE, size)
            .putExtra(EXTRA_INSTANCE, instance)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    const val ACTION_OPEN = "com.example.widget.action.OPEN_SLOT"
    const val EXTRA_SLOT = "slot"
    const val EXTRA_SIZE = "size"
    const val EXTRA_INSTANCE = "instance"
}

/** Redraws the placed widgets that show one of [designs], or all of them. */
internal suspend fun redraw(context: Context, vararg designs: String) {
    val manager = GlanceAppWidgetManager(context)
    val prefs = HomeWidgetPlugin.getData(context)
    val widget = SlotWidget()
    for (id in manager.getGlanceIds(SlotWidget::class.java)) {
        val shown = Slots.shown(prefs, manager.getAppWidgetId(id))
        if (designs.isEmpty() || shown?.widget?.id in designs) widget.update(context, id)
    }
}

/** [preview] shows one saved widget whatever the slot holds, for tests. */
class SlotWidget(private val preview: String? = null) : GlanceAppWidget() {
    override val stateDefinition: GlanceStateDefinition<*> = HomeWidgetGlanceStateDefinition()

    override val sizeMode: SizeMode = SizeMode.Responsive(
        setOf(DpSize(110.dp, 110.dp), DpSize(230.dp, 110.dp), DpSize(230.dp, 230.dp)),
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val slot = GlanceAppWidgetManager(context).getAppWidgetId(id)
        val size = Slots.size(context, slot)
        provideContent {
            val here = LocalContext.current
            val prefs = currentState<HomeWidgetGlanceState>().preferences
            val shown = if (preview == null) Slots.shown(prefs, slot) else Slots.find(prefs, preview)
            val open = actionStartActivity(Slots.intent(here, slot, size, shown?.instance))
            // Screen readers (and UI tests) know the slot by its size.
            val label = here.getString(
                when (size) {
                    "2x2" -> R.string.slot_2x2
                    "4x4" -> R.string.slot_4x4
                    else -> R.string.slot_4x2
                },
            )
            if (shown == null) {
                val look = WidgetBaseConfig.parse(prefs.getString(BLANK, null))
                val f = Face(here, look, resolveGlancePalette(look, here), LocalSize.current, prefs, BLANK)
                Card(f, GlanceModifier.fillMaxSize(), open, CatalogWidget.PADDING, label = label) { Blank(f, size) }
                return@provideContent
            }
            val config = shown.config
            val f = Face(
                here, config, resolveGlancePalette(config, here), LocalSize.current, prefs, shown.key,
            )
            val body = @Composable { shown.widget.Body(f) }
            val height = shown.widget.height
            if (height == null) {
                Card(f, GlanceModifier.fillMaxSize(), open, shown.widget.padding, shown.widget.alignment, label, body)
            } else {
                Box(GlanceModifier.fillMaxSize().clickable(open), contentAlignment = Alignment.Center) {
                    Card(
                        f, GlanceModifier.fillMaxWidth().height(height),
                        open, shown.widget.padding, shown.widget.alignment, label, body,
                    )
                }
            }
        }
    }

    @Composable
    private fun Card(
        f: Face,
        modifier: GlanceModifier,
        onClick: Action,
        padding: androidx.compose.ui.unit.Dp,
        alignment: Alignment = Alignment.Center,
        label: String,
        body: @Composable () -> Unit,
    ) = Box(
        modifier = modifier
            .background(f.palette.frame)
            .cornerRadius(f.config.cornerRadius.dp)
            .clickable(onClick)
            .semantics { contentDescription = label }
            .padding(padding),
        contentAlignment = alignment,
        content = body,
    )

    /** An empty card that says how to fill it. */
    @Composable
    private fun Blank(f: Face, size: String) = Column(
        GlanceModifier.fillMaxSize(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Glyph(R.drawable.ic_w_add, f.accent, 32)
        Spacer(GlanceModifier.height(6.dp))
        Line("Tap to choose a widget", f.palette.fg, 14, maxLines = 2, align = TextAlign.Center)
        Line(size.replace('x', '×'), f.palette.muted, 12, weight = FontWeight.Medium)
    }

    internal companion object {
        /** The app's own look, for slots nothing was chosen for yet. */
        const val BLANK = "blank_config"
    }
}

abstract class SlotReceiver : HomeWidgetGlanceWidgetReceiver<SlotWidget>() {
    override val glanceAppWidget = SlotWidget()

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        super.onUpdate(context, appWidgetManager, appWidgetIds)
        val prefs = HomeWidgetPlugin.getData(context)
        if (appWidgetIds.any { Slots.shown(prefs, it)?.widget?.fetches == true }) RefreshWorker.enqueue(context)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        Slots.forget(context, appWidgetIds)
    }

    override fun onRestored(context: Context, oldWidgetIds: IntArray, newWidgetIds: IntArray) {
        Slots.renumber(context, oldWidgetIds, newWidgetIds)
        super.onRestored(context, oldWidgetIds, newWidgetIds)
    }
}

class SmallWidgetReceiver : SlotReceiver()

class WideWidgetReceiver : SlotReceiver()

class LargeWidgetReceiver : SlotReceiver()

/** What happens on the phone that placed widgets have to follow. */
class WidgetEvents : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val done = goAsync()
        CoroutineScope(Dispatchers.Default).launch {
            try {
                handle(context, intent)
            } finally {
                done?.finish()
            }
        }
    }

    private suspend fun handle(context: Context, intent: Intent) {
        when (intent.action) {
            PLACED -> {
                val shown = fill(context, intent) ?: return
                redraw(context, shown.widget.id)
                if (shown.widget.fetches) RefreshWorker.enqueue(context)
            }
            Pomodoro.DONE -> intent.getStringExtra(Pomodoro.KEY)?.let { Pomodoro.edit(context, it) {} }
            Intent.ACTION_POWER_CONNECTED, Intent.ACTION_POWER_DISCONNECTED ->
                redraw(context, "battery_ring", "quick_toggles")
            else -> redraw(context)
        }
    }

    /** Gives a widget placed from the app what it was added for. */
    internal fun fill(context: Context, intent: Intent): Shown? {
        val slot = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, 0)
        val instance = intent.getStringExtra(Slots.EXTRA_INSTANCE)
        if (slot == 0 || instance == null) return null
        Slots.fill(context, slot, instance)
        return Slots.shown(HomeWidgetPlugin.getData(context), slot)
    }

    companion object {
        const val PLACED = "com.example.widget.PLACED"
    }
}
