package com.example.widget

import android.Manifest
import android.app.Application
import android.content.ComponentName
import android.content.ContentProvider
import android.content.ContentValues
import android.content.Intent
import android.content.IntentFilter
import android.speech.RecognizerIntent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.database.Cursor
import android.database.MatrixCursor
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Outline
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.InsetDrawable
import android.graphics.drawable.LayerDrawable
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.net.Uri
import android.os.BatteryManager
import android.os.Environment
import android.os.SystemClock
import android.provider.CalendarContract
import android.provider.Settings
import android.view.View
import android.view.ViewGroup
import android.widget.Chronometer
import android.widget.FrameLayout
import android.widget.TextClock
import android.widget.TextView
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.appwidget.ExperimentalGlanceRemoteViewsApi
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.compose
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetPlugin
import kotlinx.coroutines.runBlocking
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import org.robolectric.shadows.ShadowContentResolver
import org.robolectric.shadows.ShadowStatFs
import java.io.File
import java.time.LocalDate
import java.time.ZoneId

/**
 * Builds every home-screen widget at every size, the way a launcher
 * would, and checks that something readable comes out. Set WIDGET_SHOTS
 * to a folder to keep the pictures.
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(application = Application::class, sdk = [26, 34], qualifiers = "w411dp-h891dp-420dpi")
@OptIn(ExperimentalGlanceRemoteViewsApi::class)
class HomeScreenWidgetsTest {
    private val context: Application = RuntimeEnvironment.getApplication()
    private val prefs get() = HomeWidgetPlugin.getData(context)
    private val density = context.resources.displayMetrics.density

    private val sizes = mapOf(
        "2x2" to DpSize(168.dp, 168.dp),
        "4x2" to DpSize(352.dp, 168.dp),
        "4x4" to DpSize(352.dp, 352.dp),
    )

    private fun save(id: String, content: JSONObject, look: JSONObject = JSONObject()) {
        val json = JSONObject()
            .put("widgetId", id).put("mode", "oled").put("accent", 0xFFF0A202)
            .put("opacity", 1).put("cornerRadius", 28).put("content", content)
        for (key in look.keys()) json.put(key, look.get(key))
        prefs.edit().putString("${id}_config", json.toString()).commit()
    }

    private fun draw(widget: GlanceAppWidget, size: DpSize): View {
        val views = runBlocking {
            widget.compose(context, size = size, state = HomeWidgetGlanceState(prefs))
        }
        val parent = FrameLayout(context)
        val view = views.apply(context, parent)
        parent.addView(view)
        val w = (size.width.value * density).toInt()
        val h = (size.height.value * density).toInt()
        parent.measure(
            View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY),
        )
        parent.layout(0, 0, w, h)
        return parent
    }

    private fun texts(view: View): List<TextView> = when {
        // Older Android fills clocks in only once they are on a screen.
        view is TextClock -> listOf(view)
        view is TextView -> if (view.visibility == View.VISIBLE && view.text.isNotEmpty()) listOf(view) else emptyList()
        view is ViewGroup -> (0 until view.childCount).flatMap { texts(view.getChildAt(it)) }
        else -> emptyList()
    }

    private fun words(widget: GlanceAppWidget, size: String = "4x4") =
        texts(draw(widget, sizes.getValue(size))).joinToString("|") { it.text }

    /** Like a launcher, cuts rounded corners, which View.draw leaves out. */
    private fun paint(view: View, canvas: Canvas) {
        if (view.visibility != View.VISIBLE) return
        canvas.save()
        if (view.clipToOutline) {
            val outline = Outline().also { view.outlineProvider.getOutline(view, it) }
            val rect = Rect()
            if (outline.getRect(rect)) {
                val shape = Path()
                shape.addRoundRect(RectF(rect), outline.radius, outline.radius, Path.Direction.CW)
                canvas.clipPath(shape)
            }
        }
        if (view is ViewGroup) {
            view.background?.run {
                setBounds(0, 0, view.width, view.height)
                draw(canvas)
            }
            for (i in 0 until view.childCount) {
                val child = view.getChildAt(i)
                canvas.save()
                canvas.translate(child.left.toFloat(), child.top.toFloat())
                paint(child, canvas)
                canvas.restore()
            }
        } else {
            view.draw(canvas)
        }
        canvas.restore()
    }

    /**
     * Draws the pictures Android shows in its widget list. Run after
     * changing how a widget looks, from the android folder:
     *
     *   WIDGET_PREVIEWS=app/src/main/res/drawable-nodpi \
     *     ./gradlew :app:testDebugUnitTest
     */
    @Test
    @Config(sdk = [34], qualifiers = "w411dp-h891dp-xxhdpi")
    fun renderPreviews() {
        val folder = System.getenv("WIDGET_PREVIEWS")
        assumeTrue(folder != null)
        SystemClock.setCurrentTimeMillis(
            LocalDate.now().atTime(10, 8, 30).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli(),
        )
        fillCalendar()
        playMusic()
        installApps()
        hearSpeech()
        // 64 GB, 42 of them free, in blocks of 4 KB.
        ShadowStatFs.registerStats(Environment.getDataDirectory(), 15_625_000, 10_253_906, 10_253_906)
        context.sendStickyBroadcast(
            Intent(Intent.ACTION_BATTERY_CHANGED).putExtra(BatteryManager.EXTRA_LEVEL, 78)
                .putExtra(BatteryManager.EXTRA_SCALE, 100)
                .putExtra(BatteryManager.EXTRA_STATUS, BatteryManager.BATTERY_STATUS_CHARGING),
        )
        // One look for all of them.
        for (id in widgets.keys - "battery_ring" + "battery") {
            if (!prefs.contains("${id}_config")) save(id, JSONObject())
        }
        val cells = Regex("""targetCell(?:Width|Height)="(\d)"""")
        for ((id, widget) in widgets) {
            val info = File("src/main/res/xml/${id}_widget_info.xml").readText()
            val (across, down) = cells.findAll(info).map { it.groupValues[1].toInt() }.toList()
            val size = DpSize(if (across == 4) 352.dp else 168.dp, listOf(0.dp, 64.dp, 168.dp, 168.dp, 352.dp)[down])
            val view = draw(widget, size)
            val full = Bitmap.createBitmap(view.width, view.height, Bitmap.Config.ARGB_8888)
            paint(view, Canvas(full))
            val small = Bitmap.createScaledBitmap(full, view.width * 2 / 3, view.height * 2 / 3, true)
            File(File("").absoluteFile.resolve("..").resolve(folder!!), "preview_$id.png").outputStream().use {
                small.compress(Bitmap.CompressFormat.PNG, 100, it)
            }
        }
    }

    /** Four made-up apps, so no real one's icon ships with this one. */
    /** A speech recogniser, as phones with the Google app have. */
    private fun hearSpeech() {
        val packages = shadowOf(context.packageManager)
        val voice = ComponentName("sample.voice", "sample.voice.Listen")
        packages.addActivityIfNotPresent(voice)
        packages.addIntentFilterForActivity(
            voice,
            IntentFilter(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                addCategory(Intent.CATEGORY_DEFAULT)
            },
        )
    }

    private fun installApps() {
        val packages = shadowOf(context.packageManager)
        val apps = listOf(
            Triple("Chat", R.drawable.ic_w_people, 0xFF2E7D5B),
            Triple("Photos", R.drawable.ic_w_photo_library, 0xFF7B4FA3),
            Triple("Music", R.drawable.ic_w_music_note, 0xFFB8473D),
            Triple("Calendar", R.drawable.ic_w_event, 0xFF2F6DB5),
        )
        for ((name, icon, color) in apps) {
            val pkg = "sample.${name.lowercase()}"
            val main = ComponentName(pkg, "$pkg.Main")
            packages.installPackage(
                PackageInfo().apply {
                    packageName = pkg
                    applicationInfo = ApplicationInfo().apply {
                        packageName = pkg
                        nonLocalizedLabel = name
                    }
                },
            )
            packages.addActivityIfNotPresent(main)
            packages.addIntentFilterForActivity(
                main,
                IntentFilter(Intent.ACTION_MAIN).apply { addCategory(Intent.CATEGORY_LAUNCHER) },
            )
            packages.setApplicationIcon(
                pkg,
                LayerDrawable(
                    arrayOf(
                        GradientDrawable().apply {
                            setColor(color.toInt())
                            cornerRadius = 30f
                        },
                        InsetDrawable(context.getDrawable(icon), 24),
                    ),
                ),
            )
        }
        save(
            "app_shortcuts",
            JSONObject().put("packages", JSONArray(apps.map { "sample.${it.first.lowercase()}" })),
        )
    }

    /** A plain landscape, so no one's picture ships. */
    private fun landscape() = Bitmap.createBitmap(900, 700, Bitmap.Config.ARGB_8888).also {
        val canvas = Canvas(it)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.shader = LinearGradient(
            0f, 0f, 0f, 560f, Color.rgb(49, 80, 122), Color.rgb(242, 184, 128), Shader.TileMode.CLAMP,
        )
        canvas.drawPaint(paint)
        paint.shader = null
        paint.color = Color.rgb(255, 233, 199)
        canvas.drawCircle(560f, 330f, 60f, paint)
        for ((color, tops) in listOf(
            Color.rgb(107, 91, 123) to listOf(430f, 260f, 440f, 310f, 470f),
            Color.rgb(44, 62, 80) to listOf(590f, 470f, 560f, 600f, 500f),
        )) {
            paint.color = color
            val hills = Path().apply { moveTo(0f, 700f) }
            tops.forEachIndexed { i, top -> hills.lineTo(i * 225f, top) }
            canvas.drawPath(hills.apply { lineTo(900f, 700f) }, paint)
        }
    }

    private fun shoot(name: String, view: View) {
        val folder = System.getenv("WIDGET_SHOTS") ?: return
        val bitmap = Bitmap.createBitmap(view.width, view.height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawColor(Color.rgb(96, 120, 130))
        paint(view, canvas)
        File(folder).mkdirs()
        File(folder, "$name.png").outputStream().use {
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
        }
    }

    private val widgets: Map<String, GlanceAppWidget> = mapOf(
        "stacked_clock" to StackedClockWidget(),
        "today_glance" to TodayGlanceWidget(),
        "month_calendar" to MonthCalendarWidget(),
        "weather_now" to WeatherNowWidget(),
        "battery_ring" to BatteryRingWidget(),
        "tasks" to TasksWidget(),
        "pinned_note" to PinnedNoteWidget(),
        "daily_quote" to DailyQuoteWidget(),
        "photo_frame" to PhotoFrameWidget(),
        "countdown" to CountdownWidget(),
        "quick_toggles" to QuickTogglesWidget(),
        "habit_streak" to HabitStreakWidget(),
        "world_clock" to WorldClockWidget(),
        "pomodoro" to PomodoroWidget(),
        "now_playing" to NowPlayingWidget(),
        "favourite_contacts" to FavouriteContactsWidget(),
        "app_shortcuts" to AppShortcutsWidget(),
        "expense_snapshot" to ExpenseSnapshotWidget(),
        "steps_activity" to StepsActivityWidget(),
        "sun_moon" to SunMoonWidget(),
        "search_bar" to SearchBarWidget(),
        "photo_slideshow" to PhotoSlideshowWidget(),
        "water_tracker" to WaterTrackerWidget(),
        "year_progress" to YearProgressWidget(),
        "agenda" to AgendaWidget(),
    )

    private val today = LocalDate.now().toString()

    @Before
    fun fill() {
        val photo = File(context.filesDir, "photo.png")
        photo.outputStream().use { landscape().compress(Bitmap.CompressFormat.PNG, 90, it) }
        save("photo_frame", JSONObject().put("url", photo.path))
        save(
            "photo_slideshow",
            JSONObject().put("urls", JSONArray(listOf(photo.path, photo.path))).put("shape", "rounded"),
        )
        save("water_tracker", JSONObject().put("goal", 8).put("day", today).put("count", 5))
        save("steps_activity", JSONObject().put("goal", 8000))
        prefs.edit().putString(
            "steps_data",
            JSONObject().put("day", today).put("steps", 6240).toString(),
        ).commit()
        save(
            "expense_snapshot",
            JSONObject().put("currency", "₦").put("weeklyBudget", 50000)
                .put("expenses", JSONArray().put(JSONObject().put("amount", 12500).put("date", today))),
        )
        save(
            "favourite_contacts",
            JSONObject().put(
                "contacts",
                JSONArray(
                    listOf("Ada Obi", "Tunde", "Chioma Eze").map {
                        JSONObject().put("name", it).put("phone", "+234 800 000 0000")
                    },
                ),
            ),
        )
        Weather.write(
            prefs,
            "",
            JSONObject().put("name", "Lagos").put("temp", 29.4).put("high", 32).put("low", 24)
                .put("code", 2).put("isDay", true).put("sunrise", "06:58").put("sunset", "18:41")
                .put("hours", JSONArray(listOf("Now|29.4", "15:00|30", "16:00|29", "17:00|28", "18:00|27"))),
        )
        save("tasks", JSONObject().put("items", JSONArray().put(JSONObject().put("text", "Reply to Ada").put("done", true))
                    .put(JSONObject().put("text", "Pick up parcel")).put(JSONObject().put("text", "Water the plants"))))
        save("pinned_note", JSONObject().put("title", "NOTE").put("body", "Buy plant milk"))
        save("habit_streak", JSONObject().put("name", "Read 10 pages").put("goal", 5)
            .put("checkins", JSONArray((1L..4L).map { LocalDate.now().minusDays(it).toString() })))
        save("daily_quote", JSONObject().put("quote", "Small steps, every day.").put("author", "Daily quote"))
        save(
            "countdown",
            JSONObject().put("title", "Trip to Accra")
                .put("start", LocalDate.now().minusDays(24).toString() + "T00:00:00.000")
                .put("target", LocalDate.now().plusDays(36).toString() + "T00:00:00.000"),
        )
    }

    /** A calendar with one event on now and two to come. */
    private fun fillCalendar() {
        shadowOf(context).grantPermissions(Manifest.permission.READ_CALENDAR)
        val hour = 3_600_000L
        val now = System.currentTimeMillis()
        val events = listOf(
            arrayOf<Any>("Stand-up", now - hour / 2, now + hour / 2, 0),
            arrayOf<Any>("Dentist", now + 30 * hour, now + 31 * hour, 0),
            arrayOf<Any>("Football", now + 80 * hour, now + 82 * hour, 0),
        )
        ShadowContentResolver.registerProviderInternal(
            CalendarContract.AUTHORITY,
            object : ContentProvider() {
                override fun onCreate() = true
                override fun query(
                    uri: Uri, columns: Array<String>?, where: String?, args: Array<String>?, sort: String?,
                ): Cursor = MatrixCursor(columns).apply {
                    val (from, to) = uri.pathSegments.takeLast(2).map { it.toLong() }
                    for (e in events) if ((e[2] as Long) > from && (e[1] as Long) < to) addRow(e)
                }
                override fun getType(uri: Uri) = null
                override fun insert(uri: Uri, values: ContentValues?) = null
                override fun delete(uri: Uri, where: String?, args: Array<String>?) = 0
                override fun update(uri: Uri, v: ContentValues?, w: String?, a: Array<String>?) = 0
            },
        )
    }

    private fun playMusic() {
        Settings.Secure.putString(
            context.contentResolver,
            "enabled_notification_listeners",
            "${context.packageName}/${MediaNotificationListener::class.java.name}",
        )
        val controller = MediaSession(context, "player").controller
        shadowOf(controller).setMetadata(
            MediaMetadata.Builder().putString(MediaMetadata.METADATA_KEY_TITLE, "Song title")
                .putString(MediaMetadata.METADATA_KEY_ARTIST, "Artist")
                .putBitmap(
                    MediaMetadata.METADATA_KEY_ALBUM_ART,
                    landscape(),
                ).build(),
        )
        shadowOf(controller).setPlaybackState(
            PlaybackState.Builder().setState(PlaybackState.STATE_PLAYING, 0, 1f).build(),
        )
        shadowOf(context.getSystemService(MediaSessionManager::class.java)).addController(controller)
    }

    @Test
    fun calendarAndMusicComeFromThePhone() {
        fillCalendar()
        playMusic()
        for (id in listOf("agenda", "today_glance", "month_calendar", "now_playing")) {
            for ((name, size) in sizes) shoot("${id}_${name}_live", draw(widgets.getValue(id), size))
        }
        assertTrue(words(AgendaWidget()), words(AgendaWidget()).contains("Stand-up|Now, until"))
        assertTrue(words(AgendaWidget()).contains("Football"))
        assertTrue(words(TodayGlanceWidget(), "4x2").contains("Stand-up"))
        assertTrue(words(NowPlayingWidget()).contains("Song title|Artist"))
    }

    @Test
    fun aRunningTimerCountsDownByItself() {
        save(
            "pomodoro",
            JSONObject().put("minutes", 25).put("running", true)
                .put("endsAt", System.currentTimeMillis() + 600_000),
        )
        val view = draw(PomodoroWidget(), sizes.getValue("4x2"))
        shoot("pomodoro_4x2_live", view)
        assertTrue(texts(view).any { it is Chronometer && it.isCountDown })
    }

    @Test
    fun everyWidgetDrawsAtEverySize() {
        val problems = mutableListOf<String>()
        for ((id, widget) in widgets) {
            for ((name, size) in sizes) {
                val view = draw(widget, size)
                shoot("${id}_$name", view)
                val wordless = id.startsWith("photo_") || "$id $name" == "quick_toggles 2x2"
                if (!wordless && texts(view).isEmpty()) problems += "$id $name is empty"
                for (text in texts(view)) {
                    if (text.text.isNotEmpty() && (text.width == 0 || text.height == 0)) problems += "$id $name hides \"${text.text}\""
                }
            }
        }
        assertEquals(emptyList<String>(), problems)
    }

    @Test
    fun widgetsWithoutDataSayWhatToDo() {
        prefs.edit().clear().commit()
        assertTrue(words(WeatherNowWidget()).contains("Tap to use your location"))
        assertTrue(words(AgendaWidget()).contains("connect your calendar"))
        assertTrue(words(FavouriteContactsWidget()).contains("choose them"))
        assertTrue(words(NowPlayingWidget()).contains("Tap to connect it"))
        // The rest work from the start, before the app was ever opened.
        for (id in listOf("stacked_clock", "world_clock", "pomodoro", "water_tracker", "year_progress")) {
            assertTrue(id, texts(draw(widgets.getValue(id), sizes.getValue("4x2"))).isNotEmpty())
        }
    }

    @Test
    fun numbersMatchTheApp() {
        assertTrue(words(WaterTrackerWidget()).contains("5 of 8"))
        assertTrue(words(StepsActivityWidget()).contains("6,240"))
        assertTrue(words(StepsActivityWidget()).contains("1,760 to go"))
        assertTrue(words(ExpenseSnapshotWidget()).contains("₦12,500 of ₦50,000 this week"))
        assertTrue(words(WeatherNowWidget()).contains("29°"))
        save("weather_now", JSONObject().put("unit", "F"))
        assertTrue(words(WeatherNowWidget()).contains("85°"))
    }

    @Test
    fun editorChoicesReachTheHomeScreen() {
        save("pinned_note", JSONObject().put("body", "Hi").put("paper", "slate").put("textSize", "large"))
        shoot("note_slate", draw(PinnedNoteWidget(), sizes.getValue("2x2")))
        val body = texts(draw(PinnedNoteWidget(), sizes.getValue("2x2"))).last()
        assertEquals(20f, body.textSize / density, 0.5f)
        save("daily_quote", JSONObject().put("quote", "Hi").put("style", "mono"))
        shoot("quote_mono", draw(DailyQuoteWidget(), sizes.getValue("4x2")))
        assertTrue(words(QuickTogglesWidget(), "4x2").contains("Storage free"))
        assertTrue(words(QuickTogglesWidget()).contains("Chip"))
        save("expense_snapshot", JSONObject())
        assertTrue(words(ExpenseSnapshotWidget()).contains("Tap to log what you spend"))
        save("habit_streak", JSONObject())
        assertTrue(words(HabitStreakWidget()).contains("Start today"))
    }

    @Test
    fun yesterdaysCountsAreGone() {
        val yesterday = LocalDate.now().minusDays(1).toString()
        save("water_tracker", JSONObject().put("goal", 8).put("day", yesterday).put("count", 5))
        assertTrue(words(WaterTrackerWidget()).contains("0 of 8"))
        prefs.edit().putString("steps_data", """{"day":"$yesterday","steps":900}""").commit()
        assertEquals(null, stepsToday(prefs))
    }

    @Test
    fun focusTimerFollowsTheAppsRules() {
        val c = JSONObject().put("minutes", 25)
        assertEquals(1500, Pomodoro.remaining(c))
        Pomodoro.toggle(c)
        assertTrue(c.getBoolean("running"))
        c.put("endsAt", System.currentTimeMillis() - 1000).put("sessions", 3)
        Pomodoro.finish(c)
        // The fourth session earns the long break.
        assertEquals(4, c.getInt("sessions"))
        assertEquals(900, Pomodoro.remaining(c))
        Pomodoro.reset(c)
        assertEquals(1500, Pomodoro.remaining(c))
    }

    @Test
    fun changesAreMarkedForTheApp() {
        editContent(context, "water_tracker_config") { it.put("count", 6) }
        val json = JSONObject(prefs.getString("water_tracker_config", null)!!)
        assertTrue(json.getBoolean("touched"))
        assertEquals(6, json.getJSONObject("content").getInt("count"))
        // The look the user chose is still there.
        assertEquals("oled", json.getString("mode"))
    }
}
