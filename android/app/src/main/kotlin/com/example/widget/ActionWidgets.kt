package com.example.widget

import android.content.Context
import android.content.Intent
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.action.clickable
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.cornerRadius
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.ContentScale
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.layout.wrapContentSize
import androidx.glance.text.FontWeight
import android.app.AlarmManager
import android.app.PendingIntent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Shader
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.MediaMetadata
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.os.SystemClock
import android.provider.Settings
import android.widget.RemoteViews
import androidx.annotation.DrawableRes
import androidx.core.graphics.drawable.toBitmap
import androidx.glance.GlanceId
import androidx.glance.action.Action
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.appwidget.AndroidRemoteViews
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
import kotlinx.coroutines.delay
import org.json.JSONObject
import java.time.LocalDate
import kotlin.math.roundToInt

// Widgets that open something or are tapped: photos, music, timer,
// shortcuts, money, steps and water.

private val ActionKey = ActionParameters.Key<String>("action")
private val ConfigKey = ActionParameters.Key<String>("config")

/** A tap on a button that changes the widget instead of opening the app. */
class WidgetTap : ActionCallback {
    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters,
    ) {
        // The settings of the very widget that was tapped.
        val key = parameters[ConfigKey] ?: return
        when (val action = parameters[ActionKey]) {
            "timer_toggle" -> Pomodoro.edit(context, key) { Pomodoro.toggle(it) }
            "timer_reset" -> Pomodoro.edit(context, key) { Pomodoro.reset(it) }
            "slide_next" -> {
                editContent(context, key) {
                    val photos = it.optJSONArray("urls")?.length() ?: 0
                    if (photos > 0) it.put("index", (it.optInt("index") + 1) % photos)
                }
                redraw(context, "photo_slideshow")
            }
            "water_add", "water_remove" -> {
                editContent(context, key) {
                    val today = LocalDate.now().toString()
                    val count = if (it.optString("day") == today) it.optInt("count") else 0
                    val next = count + if (action == "water_add") 1 else -1
                    it.put("day", today).put("count", next.coerceIn(0, 99))
                }
                redraw(context, "water_tracker")
            }
            "torch" -> {
                Torch.toggle(context)
                redraw(context, "quick_toggles")
            }
            "play", "pause", "next", "previous" -> {
                context.mediaController()?.transportControls?.run {
                    when (action) {
                        "play" -> play()
                        "pause" -> pause()
                        "next" -> skipToNext()
                        else -> skipToPrevious()
                    }
                }
                // Players need a moment before they report the change.
                delay(400)
                redraw(context, "now_playing")
            }
        }
    }
}

private fun tap(f: Face, action: String): Action =
    actionRunCallback<WidgetTap>(actionParametersOf(ActionKey to action, ConfigKey to f.key))

private fun open(intent: Intent): Action =
    actionStartActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))

// --- Photos

/**
 * Reads a saved photo at widget size and cuts it to [shape]. Launchers
 * refuse widgets whose pictures add up to more than about a screenful.
 */
private fun photo(path: String, shape: String, wide: Boolean): Bitmap? {
    if (path.isBlank() || path.startsWith("http")) return null
    return try {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= 500) sample *= 2
        val source = BitmapFactory.decodeFile(
            path,
            BitmapFactory.Options().apply { inSampleSize = sample },
        ) ?: return null
        if (shape == "rounded") return source
        val height = 420
        val width = if (wide && shape == "squircle") 720 else height
        val scale = maxOf(width / source.width.toFloat(), height / source.height.toFloat())
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
            shader = BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(
                    Matrix().apply {
                        setScale(scale, scale)
                        postTranslate(
                            (width - source.width * scale) / 2,
                            (height - source.height * scale) / 2,
                        )
                    },
                )
            }
        }
        val outline = Path().apply {
            val w = width.toFloat()
            val h = height.toFloat()
            when (shape) {
                "circle" -> addOval(0f, 0f, w, h, Path.Direction.CW)
                "arch" -> addRoundRect(
                    0f, 0f, w, h,
                    floatArrayOf(w / 2, w / 2, w / 2, w / 2, 0f, 0f, 0f, 0f),
                    Path.Direction.CW,
                )
                else -> addRoundRect(0f, 0f, w, h, 96f, 96f, Path.Direction.CW)
            }
        }
        Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            .also { Canvas(it).drawPath(outline, paint) }
    } catch (_: Throwable) {
        null
    }
}

@Composable
private fun Photo(f: Face, path: String, caption: String, modifier: GlanceModifier = GlanceModifier) {
    val shape = f.content.optString("shape", "rounded")
    val picture = photo(path, shape, f.wide)
    if (picture == null) {
        Box(GlanceModifier.fillMaxSize().padding(14.dp)) {
            Prompt(f, R.drawable.ic_w_photo_library, "Choose a photo", "Tap to pick one.")
        }
        return
    }
    if (shape != "rounded") {
        Column(
            modifier.fillMaxSize().padding(12.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Image(
                provider = ImageProvider(picture),
                contentDescription = caption.ifBlank { "Photo" },
                contentScale = ContentScale.Fit,
                modifier = GlanceModifier.fillMaxWidth().defaultWeight(),
            )
            if (caption.isNotBlank()) Line(caption, f.palette.fg, 13, GlanceModifier.padding(top = 6.dp))
        }
        return
    }
    Box(modifier.fillMaxSize(), contentAlignment = Alignment.BottomCenter) {
        Image(
            provider = ImageProvider(picture),
            contentDescription = caption.ifBlank { "Photo" },
            contentScale = ContentScale.Crop,
            modifier = GlanceModifier.fillMaxSize(),
        )
        if (caption.isNotBlank()) {
            Box(
                GlanceModifier.fillMaxWidth()
                    .background(androidx.compose.ui.graphics.Color(0x88000000))
                    .padding(horizontal = 14.dp, vertical = 7.dp),
            ) {
                val white = androidx.compose.ui.graphics.Color.White
                Line(caption, androidx.glance.color.ColorProvider(white, white), 13)
            }
        }
    }
}

class PhotoFrameWidget : CatalogWidget("photo_frame") {
    override val padding: Dp = 0.dp

    @Composable
    override fun Body(f: Face) =
        Photo(f, f.content.optString("url"), f.content.optString("caption"))
}

class PhotoSlideshowWidget : CatalogWidget("photo_slideshow") {
    override val padding: Dp = 0.dp

    @Composable
    override fun Body(f: Face) {
        val photos = f.content.optJSONArray("urls").strings()
        // A new photo every half hour, and the next one on a tap.
        val step = System.currentTimeMillis() / 1_800_000 + f.content.optInt("index")
        val index = if (photos.isEmpty()) 0 else (step % photos.size).toInt()
        Photo(
            f,
            photos.getOrElse(index) { "" },
            f.content.optJSONArray("captions").strings().getOrElse(index) { "" },
            if (photos.size > 1) GlanceModifier.clickable(tap(f, "slide_next")) else GlanceModifier,
        )
    }
}

// --- Music

class NowPlayingWidget : CatalogWidget("now_playing") {
    @Composable
    override fun Body(f: Face) {
        if (!f.context.hasNotificationAccess()) {
            Prompt(f, R.drawable.ic_w_music_note, "Your music here", "Tap to connect it.")
            return
        }
        val player = f.context.mediaController()
        val track = player?.metadata
        val title = track?.getString(MediaMetadata.METADATA_KEY_TITLE)
            ?: track?.getString(MediaMetadata.METADATA_KEY_DISPLAY_TITLE)
        if (title.isNullOrBlank()) {
            Prompt(f, R.drawable.ic_w_music_note, "Nothing playing", "Start a song in your music app.")
            return
        }
        val artist = track?.getString(MediaMetadata.METADATA_KEY_ARTIST)
            ?: track?.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)
        val playing = player?.playbackState?.state == PlaybackState.STATE_PLAYING
        val art = (
            track?.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART)
                ?: track?.getBitmap(MediaMetadata.METADATA_KEY_ART)
            )?.let {
            if (it.isRecycled) {
                null
            } else {
                try {
                    Bitmap.createScaledBitmap(it, 240, 240, true)
                } catch (_: Throwable) {
                    null
                }
            }
        }

        Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
            Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                if (art != null && f.wide) {
                    Image(
                        provider = ImageProvider(art),
                        contentDescription = null,
                        contentScale = ContentScale.Crop,
                        modifier = GlanceModifier.size(if (f.tall) 96.dp else 52.dp).cornerRadius(14.dp),
                    )
                    Spacer(GlanceModifier.width(12.dp))
                }
                Column(GlanceModifier.defaultWeight()) {
                    Line(title, f.palette.fg, 15, maxLines = if (f.tall) 2 else 1)
                    Line(artist.orEmpty(), f.palette.muted, 12)
                }
            }
            Spacer(GlanceModifier.height(8.dp))
            Row(GlanceModifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                if (f.wide) {
                    RoundButton(R.drawable.ic_w_skip_previous, "Previous", f, tap(f, "previous"))
                    Spacer(GlanceModifier.width(12.dp))
                }
                RoundButton(
                    if (playing) R.drawable.ic_w_pause else R.drawable.ic_w_play_arrow,
                    if (playing) "Pause" else "Play",
                    f,
                    tap(f, if (playing) "pause" else "play"),
                    filled = true,
                )
                Spacer(GlanceModifier.width(12.dp))
                RoundButton(R.drawable.ic_w_skip_next, "Next", f, tap(f, "next"))
            }
        }
    }
}

// --- Focus timer

/** The same rules as pomodoroFinished in action_faces.dart. */
internal object Pomodoro {
    const val KEY = "config"
    const val DONE = "com.example.widget.POMODORO_DONE"

    private fun minutes(c: JSONObject) = c.optDouble("minutes", 25.0).roundToInt().coerceIn(1, 180)

    private fun breakSeconds(sessions: Int) =
        if (sessions > 0 && sessions % 4 == 0) 15 * 60 else 5 * 60

    fun total(c: JSONObject) =
        if (c.optBoolean("onBreak")) breakSeconds(c.optInt("sessions")) else minutes(c) * 60

    fun remaining(c: JSONObject): Int = if (c.optBoolean("running")) {
        ((c.optLong("endsAt") - System.currentTimeMillis() + 999) / 1000).toInt().coerceAtLeast(0)
    } else {
        c.optInt("remaining", total(c))
    }

    fun finish(c: JSONObject) {
        if (!c.optBoolean("running") || c.optLong("endsAt") > System.currentTimeMillis()) return
        c.put("running", false).put("endsAt", 0)
        if (c.optBoolean("onBreak")) {
            c.put("onBreak", false)
        } else {
            c.put("onBreak", true).put("sessions", c.optInt("sessions") + 1)
        }
        c.put("remaining", total(c))
    }

    fun toggle(c: JSONObject) {
        val left = remaining(c)
        if (c.optBoolean("running")) {
            c.put("running", false).put("remaining", left).put("endsAt", 0)
        } else {
            val from = if (left == 0) total(c) else left
            c.put("running", true).put("remaining", from)
                .put("endsAt", System.currentTimeMillis() + from * 1000L)
        }
    }

    fun reset(c: JSONObject) {
        c.put("running", false).put("endsAt", 0).put("onBreak", false)
        c.put("remaining", minutes(c) * 60)
    }

    suspend fun edit(context: Context, key: String, change: (JSONObject) -> Unit) {
        editContent(context, key) {
            finish(it)
            change(it)
        }
        redraw(context, "pomodoro")
    }

    /** Wakes the widget when the time is up, so it can show the break. */
    fun schedule(context: Context, key: String, c: JSONObject) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val done = PendingIntent.getBroadcast(
            context,
            key.hashCode(), // Every timer keeps its own alarm.
            Intent(context, WidgetEvents::class.java).setAction(DONE).putExtra(KEY, key),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (c.optBoolean("running")) {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, c.optLong("endsAt"), done)
        } else {
            alarms.cancel(done)
        }
    }
}

class PomodoroWidget : CatalogWidget("pomodoro") {
    @Composable
    override fun Body(f: Face) {
        val c = f.content
        val endsAt = c.optLong("endsAt")
        Pomodoro.finish(c)
        val running = c.optBoolean("running")
        androidx.compose.runtime.remember(f.key, running, endsAt) {
            Pomodoro.schedule(f.context, f.key, c)
        }
        val left = Pomodoro.remaining(c)
        val state = when {
            c.optBoolean("onBreak") -> if (running) "On a break" else "Time for a break"
            running -> "Focusing"
            else -> "Ready to focus"
        }
        val sessions = c.optInt("sessions")
        val done = if (sessions == 1) "1 session done" else "$sessions sessions done"
        val buttons = @Composable {
            Row(verticalAlignment = Alignment.CenterVertically) {
                RoundButton(
                    if (running) R.drawable.ic_w_pause else R.drawable.ic_w_play_arrow,
                    if (running) "Pause" else "Start",
                    f,
                    tap(f, "timer_toggle"),
                    filled = true,
                )
                Spacer(GlanceModifier.width(10.dp))
                RoundButton(R.drawable.ic_w_restart_alt, "Reset", f, tap(f, "timer_reset"))
            }
        }
        if (f.wide) {
            Row(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
                Column(GlanceModifier.defaultWeight()) {
                    Line(state, f.palette.muted, 13)
                    Remaining(f, running, left, 40)
                    Line(done, f.palette.muted, 12)
                }
                buttons()
            }
        } else {
            Column(
                GlanceModifier.fillMaxSize(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Remaining(f, running, left, 28)
                Spacer(GlanceModifier.height(6.dp))
                buttons()
            }
        }
    }

    /** Counts down by itself while running. */
    @Composable
    private fun Remaining(f: Face, running: Boolean, seconds: Int, size: Int) {
        if (!running) {
            Line("%02d:%02d".format(seconds / 60, seconds % 60), f.palette.fg, size)
            return
        }
        val views = RemoteViews(f.context.packageName, R.layout.widget_timer).apply {
            setChronometerCountDown(R.id.timer, true)
            setChronometer(
                R.id.timer,
                SystemClock.elapsedRealtime() + seconds * 1000L,
                null,
                true,
            )
            setTextViewTextSize(R.id.timer, android.util.TypedValue.COMPLEX_UNIT_SP, size.toFloat())
            paint(f.context, R.id.timer, f.palette.fgDay, f.palette.fgNight)
        }
        AndroidRemoteViews(views, GlanceModifier.wrapContentSize())
    }
}

// --- People and apps

class FavouriteContactsWidget : CatalogWidget("favourite_contacts") {
    @Composable
    override fun Body(f: Face) {
        val people = f.content.optJSONArray("contacts").objects()
            .filter { it.optString("phone").isNotBlank() }
        if (people.isEmpty()) {
            Prompt(f, R.drawable.ic_w_people, "Your favourite people", "Tap to choose them.")
            return
        }
        Tiles(f, people) { person ->
            val name = person.optString("name")
            val phone = person.optString("phone").trim()
            Column(
                GlanceModifier.clickable(open(Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + Uri.encode(phone))))),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Box(
                    GlanceModifier.size(48.dp).cornerRadius(24.dp).background(f.accent),
                    contentAlignment = Alignment.Center,
                ) {
                    val initials = name.trim().split(Regex("\\s+")).take(2)
                        .mapNotNull { it.firstOrNull()?.uppercase() }.joinToString("")
                    Line(initials.ifEmpty { "?" }, f.palette.onAccent, 17)
                }
                TileName(f, name.substringBefore(' ').ifEmpty { phone })
            }
        }
    }
}

/** Four in a row, or a square of four on a small widget. */
@Composable
private fun <T> Tiles(
    f: Face,
    all: List<T>,
    below: @Composable () -> Unit = {},
    tile: @Composable (T) -> Unit,
) {
    val across = if (f.wide) 4 else 2
    val rows = all.take(across * if (f.tall || !f.wide) 2 else 1).chunked(across)
    Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
        for (row in rows) {
            Row(GlanceModifier.fillMaxWidth().padding(vertical = 6.dp)) {
                for (item in row) {
                    Box(GlanceModifier.defaultWeight(), contentAlignment = Alignment.Center) { tile(item) }
                }
                // A short last row lines up with the one above.
                if (rows.size > 1) {
                    repeat(across - row.size) { Spacer(GlanceModifier.defaultWeight()) }
                }
            }
        }
        below()
    }
}

/** The name under a tile. Small widgets only have room for the icon. */
@Composable
private fun TileName(f: Face, name: String) {
    if (!f.wide) return
    Spacer(GlanceModifier.height(4.dp))
    Line(name, f.palette.fg, 12)
}

class AppShortcutsWidget : CatalogWidget("app_shortcuts") {
    private class Shortcut(val label: String, val icon: Bitmap, val launch: Intent)

    @Composable
    override fun Body(f: Face) {
        val packages = f.content.optJSONArray("packages").strings().filter { it.isNotBlank() }
            .ifEmpty { f.context.defaultApps().mapNotNull { it["packageName"] } }
        val apps = packages.take(8).mapNotNull { shortcut(f.context, it.trim()) }
        if (apps.isEmpty()) {
            Prompt(f, R.drawable.ic_w_apps, "Your apps, one tap away", "Tap to choose them.")
            return
        }
        Tiles(f, apps) { app ->
            Column(
                GlanceModifier.clickable(open(app.launch)),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Image(ImageProvider(app.icon), contentDescription = app.label, modifier = GlanceModifier.size(48.dp))
                TileName(f, app.label)
            }
        }
    }

    private fun shortcut(context: Context, pkg: String): Shortcut? = try {
        val pm = context.packageManager
        pm.getLaunchIntentForPackage(pkg)?.let {
            Shortcut(
                pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString(),
                pm.getApplicationIcon(pkg).toBitmap(72, 72),
                it,
            )
        }
    } catch (_: Throwable) {
        null
    }
}

// --- Phone controls

/** The torch is the one switch Android lets a widget flip itself. */
internal object Torch {
    @Volatile
    var on = false
        private set

    fun sync(enabled: Boolean) {
        on = enabled
    }

    fun set(context: Context, enable: Boolean): Boolean {
        return try {
            val cameras = context.getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return false
            val flash = cameras.cameraIdList.firstOrNull {
                cameras.getCameraCharacteristics(it).get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
            } ?: return false
            cameras.setTorchMode(flash, enable)
            on = enable
            true
        } catch (_: Exception) {
            // The camera is in use, or there is no flash.
            false
        }
    }

    fun toggle(context: Context) {
        set(context, !on)
    }
}

internal fun resolveSettingsIntent(context: Context, vararg actions: String): Intent {
    val pm = context.packageManager
    for (action in actions) {
        val intent = Intent(action)
        val resolved = pm.resolveActivity(intent, 0)
        if (resolved != null && resolved.activityInfo?.exported == true) return intent
    }
    return Intent(Settings.ACTION_SETTINGS)
}

private fun systemToggleOn(context: Context, key: String): Boolean = try {
    when (key) {
        "wifi" -> (context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? android.net.wifi.WifiManager)
            ?.isWifiEnabled == true
        "bluetooth" -> Settings.Global.getInt(context.contentResolver, Settings.Global.BLUETOOTH_ON) != 0
        "data" -> Settings.Global.getInt(context.contentResolver, "mobile_data") != 0
        "location" -> {
            val lm = context.getSystemService(Context.LOCATION_SERVICE) as? android.location.LocationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) lm?.isLocationEnabled == true else true
        }
        else -> false
    }
} catch (_: Exception) {
    false
}

class QuickTogglesWidget : CatalogWidget("quick_toggles") {
    private class Tile(val label: String, @DrawableRes val icon: Int, val action: Action, val on: Boolean = false)

    @Composable
    override fun Body(f: Face) {
        val wifi = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            resolveSettingsIntent(f.context, Settings.Panel.ACTION_INTERNET_CONNECTIVITY, Settings.ACTION_WIFI_SETTINGS)
        } else {
            resolveSettingsIntent(f.context, Settings.ACTION_WIFI_SETTINGS)
        }
        val bluetooth = resolveSettingsIntent(f.context, Settings.ACTION_BLUETOOTH_SETTINGS)
        val data = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            resolveSettingsIntent(
                f.context,
                Settings.Panel.ACTION_INTERNET_CONNECTIVITY,
                Settings.ACTION_DATA_USAGE_SETTINGS,
                Settings.ACTION_DATA_ROAMING_SETTINGS,
                Settings.ACTION_NETWORK_OPERATOR_SETTINGS,
                Settings.ACTION_WIRELESS_SETTINGS,
            )
        } else {
            resolveSettingsIntent(
                f.context,
                Settings.ACTION_DATA_USAGE_SETTINGS,
                Settings.ACTION_DATA_ROAMING_SETTINGS,
                Settings.ACTION_NETWORK_OPERATOR_SETTINGS,
                Settings.ACTION_WIRELESS_SETTINGS,
            )
        }
        val location = resolveSettingsIntent(f.context, Settings.ACTION_LOCATION_SOURCE_SETTINGS)
        val tiles = listOf(
            Tile("Torch", R.drawable.ic_w_flashlight_on, tap(f, "torch"), Torch.on),
            Tile("Wi-Fi", R.drawable.ic_w_wifi, open(wifi), systemToggleOn(f.context, "wifi")),
            Tile("Bluetooth", R.drawable.ic_w_bluetooth, open(bluetooth), systemToggleOn(f.context, "bluetooth")),
            Tile("Data", R.drawable.ic_w_signal_cellular_alt, open(data), systemToggleOn(f.context, "data")),
            Tile("Location", R.drawable.ic_w_location_on, open(location), systemToggleOn(f.context, "location")),
        )
        Tiles(f, tiles, below = { if (f.wide) Details(f) }) { tile ->
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                RoundButton(tile.icon, tile.label, f, tile.action, filled = tile.on, size = 48)
                TileName(f, tile.label)
            }
        }
    }

    /** What the phone says about itself, on widgets with the room. */
    @Composable
    private fun Details(f: Face) {
        val free = StatFs(Environment.getDataDirectory().path).availableBytes
        val chip = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) Build.SOC_MODEL else Build.HARDWARE
        Panels(
            f,
            "Storage free" to "%.2fG".format(free / 1_000_000_000.0),
            "Battery" to (readBattery(f.context).level?.let { "$it%" } ?: "—"),
            "System" to "Android ${Build.VERSION.RELEASE}",
        )
        if (f.tall) Panels(f, "Phone" to Build.MODEL, "Chip" to chip)
    }

    @Composable
    private fun Panels(f: Face, vararg panels: Pair<String, String>) =
        Row(GlanceModifier.fillMaxWidth().padding(top = 6.dp)) {
            panels.forEachIndexed { i, (label, value) ->
                if (i > 0) Spacer(GlanceModifier.width(6.dp))
                Column(
                    GlanceModifier.defaultWeight().cornerRadius(14.dp).background(f.palette.tint)
                        .padding(horizontal = 10.dp, vertical = 5.dp),
                ) {
                    Line(label, f.palette.muted, 10)
                    Line(value, f.palette.fg, 13)
                }
            }
        }
}

class SearchBarWidget : CatalogWidget("search_bar") {
    override val padding: Dp = 8.dp
    override val height: Dp = 64.dp

    @Composable
    override fun Body(f: Face) {
        val settings = SearchSettings.from(f.config)
        // Different actions, so Android keeps the two taps apart.
        fun box(action: String) = Intent(f.context, SearchActivity::class.java)
            .setAction(action).putExtra(SearchActivity.EXTRA_CONFIG, f.key)
        Row(
            GlanceModifier.fillMaxWidth().height(48.dp).cornerRadius(24.dp)
                .background(f.palette.tint).clickable(open(box(SearchActivity.ACTION_TYPE)))
                .padding(start = 16.dp, end = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Glyph(R.drawable.ic_w_search, f.accent, 24, "Search")
            Spacer(GlanceModifier.width(12.dp))
            Line(
                settings.shownHint,
                f.palette.muted,
                15,
                modifier = GlanceModifier.defaultWeight(),
                weight = FontWeight.Medium,
            )
            if (settings.mic && f.context.canListen()) {
                Box(
                    GlanceModifier.size(40.dp).cornerRadius(20.dp)
                        .clickable(open(box(SearchActivity.ACTION_VOICE))),
                    contentAlignment = Alignment.Center,
                ) {
                    Glyph(R.drawable.ic_w_mic, f.accent, 24, "Voice search")
                }
            }
        }
    }
}

// --- Money and health

class ExpenseSnapshotWidget : CatalogWidget("expense_snapshot") {
    @Composable
    override fun Body(f: Face) {
        val today = LocalDate.now()
        val monday = today.minusDays(today.dayOfWeek.value - 1L)
        var day = 0.0
        var week = 0.0
        for (expense in f.content.optJSONArray("expenses").objects()) {
            val amount = expense.optDouble("amount", 0.0).takeIf { it.isFinite() } ?: continue
            val date = try {
                LocalDate.parse(expense.optString("date").take(10))
            } catch (_: Exception) {
                continue
            }
            if (date == today) day += amount
            if (date >= monday && date < monday.plusDays(7)) week += amount
        }
        val empty = f.content.optJSONArray("expenses").objects().isEmpty()
        val budget = f.content.optDouble("weeklyBudget", 0.0)
        val money = { amount: Double ->
            f.content.optString("currency", "₦") + "%,d".format(amount.roundToInt())
        }
        Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
            Line("Today", f.palette.muted, 12)
            Line(money(day), f.palette.fg, if (f.wide) 32 else 24)
            Spacer(GlanceModifier.height(6.dp))
            Line(
                when {
                    empty -> "Tap to log what you spend"
                    budget > 0 -> "${money(week)} of ${money(budget)} this week"
                    else -> "${money(week)} this week"
                },
                f.palette.muted,
                12,
                maxLines = 2,
            )
            if (budget > 0) {
                Spacer(GlanceModifier.height(6.dp))
                androidx.glance.appwidget.LinearProgressIndicator(
                    progress = (week / budget).toFloat().coerceIn(0f, 1f),
                    modifier = GlanceModifier.fillMaxWidth().height(8.dp).cornerRadius(4.dp),
                    color = f.accent,
                    backgroundColor = f.palette.tint,
                )
            }
        }
    }
}

class StepsActivityWidget : CatalogWidget("steps_activity") {
    override val fetches = true

    @Composable
    override fun Body(f: Face) {
        val steps = stepsToday(f.prefs)
        if (steps == null) {
            val asked = RefreshWorker.mayCountSteps(f.context)
            Prompt(
                f,
                R.drawable.ic_w_directions_walk,
                if (asked) "No steps yet" else "Your steps today",
                if (asked) "They appear once you start walking." else "Tap to connect them.",
            )
            return
        }
        val goal = f.content.optDouble("goal", 8000.0).roundToInt().coerceAtLeast(1)
        val left = goal - steps
        val status = if (left > 0) "%,d to go".format(left) else "Goal reached"
        val fraction = steps / goal.toFloat()
        if (f.wide) {
            Row(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
                Ring(f, fraction, 84) { Line("${steps * 100L / goal}%", f.palette.fg, 16) }
                Spacer(GlanceModifier.width(16.dp))
                Column(GlanceModifier.defaultWeight()) {
                    Line("%,d".format(steps), f.palette.fg, 32)
                    Line("steps today", f.palette.fg, 13)
                    Line(status, f.palette.muted, 12)
                }
            }
        } else {
            Column(
                GlanceModifier.fillMaxSize(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Ring(f, fraction, 74) {
                    Line(if (steps >= 1000) "%.1fk".format(steps / 1000.0) else "$steps", f.palette.fg, 16)
                }
                Spacer(GlanceModifier.height(4.dp))
                Line(status, f.palette.muted, 12)
            }
        }
    }
}

class WaterTrackerWidget : CatalogWidget("water_tracker") {
    @Composable
    override fun Body(f: Face) {
        val goal = f.content.optDouble("goal", 8.0).roundToInt().coerceAtLeast(1)
        // Every day starts empty.
        val count = if (f.content.optString("day") == LocalDate.now().toString()) {
            f.content.optInt("count")
        } else {
            0
        }
        val ring = @Composable {
            Ring(f, count / goal.toFloat(), if (f.wide) 84 else 64) {
                Glyph(R.drawable.ic_w_water_drop, f.accent, if (f.wide) 32 else 26)
            }
        }
        if (f.wide) {
            Row(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
                ring()
                Spacer(GlanceModifier.width(14.dp))
                Column(GlanceModifier.defaultWeight()) {
                    Line("$count of $goal", f.palette.fg, 24)
                    Line(if (count >= goal) "Goal reached" else "glasses today", f.palette.muted, 12)
                }
                RoundButton(R.drawable.ic_w_remove, "Remove a glass", f, tap(f, "water_remove"))
                Spacer(GlanceModifier.width(8.dp))
                RoundButton(R.drawable.ic_w_add, "Add a glass", f, tap(f, "water_add"), filled = true)
            }
        } else {
            Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
                Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    ring()
                    Spacer(GlanceModifier.defaultWeight())
                    RoundButton(R.drawable.ic_w_add, "Add a glass", f, tap(f, "water_add"), filled = true)
                }
                Spacer(GlanceModifier.height(6.dp))
                Line("$count of $goal glasses", f.palette.fg, 13)
            }
        }
    }
}
