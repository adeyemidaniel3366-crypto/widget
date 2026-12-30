package com.example.widget

import android.annotation.SuppressLint
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.Build
import android.widget.RemoteViews
import androidx.annotation.DrawableRes
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.ColorFilter
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.Action
import androidx.glance.action.clickable
import androidx.glance.appwidget.AndroidRemoteViews
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.updateAll
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.wrapContentSize
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver
import es.antonborri.home_widget.HomeWidgetPlugin
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject

/** What one widget is drawn from: its settings, colours and room. */
internal class Face(
    val context: Context,
    val config: WidgetBaseConfig,
    val palette: GlancePalette,
    val size: DpSize,
    val prefs: SharedPreferences,
) {
    val content: JSONObject get() = config.content
    val wide: Boolean get() = size.width >= 200.dp
    val tall: Boolean get() = size.height >= 200.dp
    val accent: ColorProvider = androidx.glance.color.ColorProvider(palette.accent, palette.accent)
}

/**
 * A home-screen widget from the app's catalogue. The app stores its
 * settings under `<id>_config`; subclasses draw what goes on the card.
 */
abstract class CatalogWidget(id: String) : GlanceAppWidget() {
    val configKey = "${id}_config"

    override val stateDefinition: GlanceStateDefinition<*> = HomeWidgetGlanceStateDefinition()

    override val sizeMode: SizeMode = SizeMode.Responsive(
        setOf(DpSize(110.dp, 110.dp), DpSize(230.dp, 110.dp), DpSize(230.dp, 230.dp)),
    )

    /** Photos run to the edge of the card. */
    internal open val padding: Dp = 14.dp

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            val prefs = currentState<HomeWidgetGlanceState>().preferences
            val here = LocalContext.current
            val config = WidgetBaseConfig.parse(prefs.getString(configKey, null))
            val face = Face(here, config, resolveGlancePalette(config, here), LocalSize.current, prefs)
            Box(
                modifier = GlanceModifier
                    .fillMaxSize()
                    .background(face.palette.frame)
                    .cornerRadius(config.cornerRadius.dp)
                    .clickable(openApp(here))
                    .padding(padding),
                contentAlignment = Alignment.Center,
            ) { Body(face) }
        }
    }

    @Composable
    internal abstract fun Body(f: Face)
}

abstract class CatalogWidgetReceiver<T : CatalogWidget>(
    override val glanceAppWidget: T,
) : HomeWidgetGlanceWidgetReceiver<T>() {
    /** Whether this widget shows weather or steps, fetched off-screen. */
    internal open val fetches = false

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        super.onUpdate(context, manager, ids)
        if (fetches && ids.isNotEmpty()) RefreshWorker.enqueue(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED ->
                CoroutineScope(Dispatchers.Default).launch { glanceAppWidget.updateAll(context) }
        }
    }
}

/**
 * Changes a widget's content from the home screen and marks it, so the
 * app takes the change over the next time it opens.
 */
internal fun editContent(context: Context, key: String, change: (JSONObject) -> Unit) {
    val prefs = HomeWidgetPlugin.getData(context)
    val json = try {
        JSONObject(prefs.getString(key, null) ?: "{}")
    } catch (_: Exception) {
        JSONObject()
    }
    val content = json.optJSONObject("content") ?: JSONObject()
    change(content)
    json.put("content", content).put("touched", true)
    prefs.edit().putString(key, json.toString()).commit()
}

internal fun openApp(context: Context): Action = actionStartActivity(
    Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
)

internal fun JSONArray?.strings(): List<String> =
    if (this == null) emptyList() else List(length()) { optString(it) }

internal fun JSONArray?.objects(): List<JSONObject> =
    if (this == null) emptyList() else (0 until length()).mapNotNull { optJSONObject(it) }

@Composable
internal fun Line(
    text: String,
    color: ColorProvider,
    size: Int,
    modifier: GlanceModifier = GlanceModifier,
    weight: FontWeight = FontWeight.Bold,
    maxLines: Int = 1,
    align: TextAlign? = null,
) = Text(
    text,
    modifier = modifier,
    maxLines = maxLines,
    style = TextStyle(color = color, fontSize = size.sp, fontWeight = weight, textAlign = align),
)

@Composable
internal fun Glyph(
    @DrawableRes res: Int,
    tint: ColorProvider,
    size: Int,
    label: String? = null,
    modifier: GlanceModifier = GlanceModifier,
) = Image(
    provider = ImageProvider(res),
    contentDescription = label,
    colorFilter = ColorFilter.tint(tint),
    modifier = modifier.size(size.dp),
)

/** A round button that is big enough to hit. */
@Composable
internal fun RoundButton(
    @DrawableRes res: Int,
    label: String,
    f: Face,
    onClick: Action,
    filled: Boolean = false,
    size: Int = 44,
) = Box(
    modifier = GlanceModifier
        .size(size.dp)
        .cornerRadius((size / 2).dp)
        .background(if (filled) f.accent else f.palette.tint)
        .clickable(onClick),
    contentAlignment = Alignment.Center,
) {
    Glyph(res, if (filled) f.palette.onAccent else f.palette.fg, 24, label)
}

/** Icon, headline and one line of help: nothing to show yet. */
@Composable
internal fun Prompt(f: Face, @DrawableRes res: Int, title: String, body: String) = Column(
    modifier = GlanceModifier.fillMaxSize(),
    verticalAlignment = Alignment.CenterVertically,
) {
    Glyph(res, f.accent, 28)
    Spacer(GlanceModifier.height(8.dp))
    Line(title, f.palette.fg, 15, maxLines = 2)
    Spacer(GlanceModifier.height(2.dp))
    Line(body, f.palette.muted, 12, weight = FontWeight.Medium, maxLines = 2)
}

/** A clock Android keeps on time, so the widget never needs waking. */
@SuppressLint("RemoteViewLayout")
@Composable
internal fun Clock(
    f: Face,
    format: String,
    modifier: GlanceModifier = GlanceModifier,
    sizeSp: Int? = null,
    zone: String? = null,
    tone: Clocks = Clocks.TEXT,
) {
    // No size means: as large as the space allows.
    val layout = if (sizeSp == null) R.layout.widget_clock_fill else R.layout.widget_clock_text
    val views = RemoteViews(f.context.packageName, layout).apply {
        setCharSequence(R.id.clock, "setFormat12Hour", format)
        setCharSequence(R.id.clock, "setFormat24Hour", format)
        if (zone != null) setString(R.id.clock, "setTimeZone", zone)
        if (sizeSp != null) {
            setTextViewTextSize(R.id.clock, android.util.TypedValue.COMPLEX_UNIT_SP, sizeSp.toFloat())
        }
        val ink = f.palette
        paint(
            f.context,
            R.id.clock,
            tone.of(ink.accentInk.getColor(f.context), ink.fgDay),
            tone.of(ink.accentInk.getColor(f.context), ink.fgNight),
        )
    }
    // Left alone it would claim all the room of its row or column.
    AndroidRemoteViews(views, if (sizeSp == null) modifier else modifier.wrapContentSize())
}

internal enum class Clocks {
    TEXT, MUTED, ACCENT;

    fun of(accent: Color, fg: Color): Color = when (this) {
        TEXT -> fg
        MUTED -> fg.copy(alpha = 0.72f)
        ACCENT -> accent
    }
}

/** Text colour that follows dark mode where Android supports it. */
internal fun RemoteViews.paint(context: Context, id: Int, day: Color, night: Color) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        setColorInt(id, "setTextColor", day.toArgb(), night.toArgb())
    } else {
        val dark = context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
        setTextColor(id, (if (dark) night else day).toArgb())
    }
}

/** Progress ring, drawn once and scaled by the launcher. */
internal fun progressRing(fraction: Float, color: Color, track: Color): Bitmap {
    val px = 240
    val bitmap = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = px * 0.11f
        strokeCap = Paint.Cap.ROUND
    }
    val inset = paint.strokeWidth / 2 + 1
    val box = RectF(inset, inset, px - inset, px - inset)
    paint.color = track.toArgb()
    canvas.drawArc(box, 0f, 360f, false, paint)
    if (fraction > 0f) {
        paint.color = color.toArgb()
        canvas.drawArc(box, -90f, 360f * fraction.coerceIn(0.01f, 1f), false, paint)
    }
    return bitmap
}

@Composable
internal fun Ring(f: Face, fraction: Float, side: Int, inside: @Composable () -> Unit) = Box(
    modifier = GlanceModifier.size(side.dp),
    contentAlignment = Alignment.Center,
) {
    Image(
        provider = ImageProvider(
            progressRing(fraction, f.palette.accent, f.palette.accent.copy(alpha = 0.24f)),
        ),
        contentDescription = null,
        modifier = GlanceModifier.fillMaxSize(),
    )
    inside()
}
