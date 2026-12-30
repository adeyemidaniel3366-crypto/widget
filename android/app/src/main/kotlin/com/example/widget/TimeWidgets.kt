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
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.TextAlign
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.YearMonth
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.time.temporal.ChronoUnit
import java.time.temporal.IsoFields
import java.util.Locale
import kotlin.math.roundToInt

// Clock, date and weather widgets.

class StackedClockWidgetReceiver :
    CatalogWidgetReceiver<StackedClockWidget>(StackedClockWidget())

class StackedClockWidget : CatalogWidget("stacked_clock") {
    @Composable
    override fun Body(f: Face) {
        val hour24 = f.content.optBoolean("hour24", true)
        val hour = if (hour24) "HH" else "h"
        Column(GlanceModifier.fillMaxSize()) {
            Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                val date = if (f.wide) "EEE d MMM" else "EEE d"
                Clock(f, if (hour24) date else "$date · a", sizeSp = 13, tone = Clocks.ACCENT)
                if (f.content.optBoolean("showWeek", false) && f.wide) {
                    val week = LocalDate.now().get(IsoFields.WEEK_OF_WEEK_BASED_YEAR)
                    Line("  W$week", f.palette.muted, 13)
                }
                if (f.content.optBoolean("showSeconds", true)) {
                    Spacer(GlanceModifier.defaultWeight())
                    Clock(f, "ss", sizeSp = 13, tone = Clocks.MUTED)
                }
            }
            if (f.wide) {
                Clock(f, "$hour:mm", GlanceModifier.fillMaxWidth().defaultWeight())
            } else {
                Clock(f, hour, GlanceModifier.fillMaxWidth().defaultWeight())
                Clock(f, "mm", GlanceModifier.fillMaxWidth().defaultWeight(), tone = Clocks.ACCENT)
            }
        }
    }
}

class WorldClockWidgetReceiver : CatalogWidgetReceiver<WorldClockWidget>(WorldClockWidget())

/** Same names as kCityZones in widget_content.dart. */
private val cityZones = mapOf(
    "Lagos" to "Africa/Lagos",
    "Accra" to "Africa/Accra",
    "London" to "Europe/London",
    "Paris" to "Europe/Paris",
    "Cairo" to "Africa/Cairo",
    "Johannesburg" to "Africa/Johannesburg",
    "Dubai" to "Asia/Dubai",
    "Mumbai" to "Asia/Kolkata",
    "Singapore" to "Asia/Singapore",
    "Tokyo" to "Asia/Tokyo",
    "Sydney" to "Australia/Sydney",
    "New York" to "America/New_York",
    "Chicago" to "America/Chicago",
    "Denver" to "America/Denver",
    "Los Angeles" to "America/Los_Angeles",
    "São Paulo" to "America/Sao_Paulo",
)

class WorldClockWidget : CatalogWidget("world_clock") {
    @Composable
    override fun Body(f: Face) {
        val cities = f.content.optJSONArray("cities").strings()
            .filter { it in cityZones }
            .ifEmpty { listOf("Lagos", "London", "Tokyo") }
            .take(if (f.tall) 6 else 3)
        val format = if (f.content.optBoolean("hour24", true)) "HH:mm" else "h:mm a"
        Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
            for (city in cities) {
                Row(
                    GlanceModifier.fillMaxWidth().padding(vertical = 3.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(GlanceModifier.defaultWeight()) {
                        Line(city, f.palette.fg, if (f.wide) 15 else 12)
                        if (f.wide) Line(difference(city), f.palette.muted, 11)
                    }
                    Clock(f, format, sizeSp = if (f.wide) 22 else 15, zone = cityZones[city])
                }
            }
        }
    }

    private fun difference(city: String): String {
        val now = Instant.now()
        val there = ZoneId.of(cityZones[city]).rules.getOffset(now).totalSeconds
        val minutes = (there - ZoneId.systemDefault().rules.getOffset(now).totalSeconds) / 60
        if (minutes == 0) return "Same time"
        val hours = "${kotlin.math.abs(minutes) / 60}h" +
            (kotlin.math.abs(minutes) % 60).let { if (it == 0) "" else " ${it}m" }
        return if (minutes > 0) "$hours ahead" else "$hours behind"
    }
}

/** One calendar entry in the phone's own time. */
internal class Event(val title: String, val start: Long, val end: Long, val allDay: Boolean) {
    fun startDate(): LocalDate = date(start)

    /** The end is exclusive: midnight belongs to the day before. */
    fun lastDate(): LocalDate = date(maxOf(start, end - 1))

    // Android stores all-day events as UTC midnights.
    private fun date(ms: Long) = Instant.ofEpochMilli(ms)
        .atZone(if (allDay) ZoneOffset.UTC else ZoneId.systemDefault()).toLocalDate()

    private fun clock(ms: Long) = Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault())
        .format(DateTimeFormatter.ofPattern("HH:mm"))

    fun isAhead(): Boolean =
        if (allDay) !lastDate().isBefore(LocalDate.now()) else end > System.currentTimeMillis()

    fun time(): String = if (allDay) "All day" else clock(start)

    fun whenLabel(): String {
        if (!allDay && start < System.currentTimeMillis()) return "Now, until ${clock(end)}"
        val today = LocalDate.now()
        return when (val days = ChronoUnit.DAYS.between(today, startDate())) {
            in Long.MIN_VALUE..0L -> time()
            1L -> "Tomorrow, ${time()}"
            else -> dayLabel(startDate(), days) + ", ${time()}"
        }
    }

    companion object {
        fun dayLabel(day: LocalDate, away: Long): String = when {
            away <= 0 -> "Today"
            away == 1L -> "Tomorrow"
            away < 7 -> day.dayOfWeek.getDisplayName(TextStyle.SHORT, Locale.ENGLISH)
            else -> day.format(DateTimeFormatter.ofPattern("d MMM", Locale.ENGLISH))
        }

        /** Null until the calendar is connected in the app. */
        fun between(context: Context, from: LocalDate, to: LocalDate): List<Event>? {
            val zone = ZoneId.systemDefault()
            return try {
                context.calendarEvents(
                    from.atStartOfDay(zone).toInstant().toEpochMilli(),
                    to.atStartOfDay(zone).toInstant().toEpochMilli(),
                )?.map {
                    Event(
                        (it["title"] as String).ifEmpty { "Untitled event" },
                        it["startMs"] as Long,
                        it["endMs"] as Long,
                        it["allDay"] as Boolean,
                    )
                }
            } catch (_: Exception) {
                null
            }
        }

        fun upcoming(context: Context, days: Long = 14): List<Event>? =
            between(context, LocalDate.now(), LocalDate.now().plusDays(days))
                ?.filter { it.isAhead() }

        /** What is on now or next, timed events today before all-day ones. */
        fun next(events: List<Event>): Event? =
            events.firstOrNull { !it.allDay && it.startDate() <= LocalDate.now() }
                ?: events.firstOrNull()
    }
}

class TodayGlanceWidgetReceiver : CatalogWidgetReceiver<TodayGlanceWidget>(TodayGlanceWidget()) {
    override val fetches = true
}

private fun degrees(f: Face, celsius: Double): String {
    val fahrenheit = f.content.optString("unit", "C").uppercase() == "F"
    return "${(if (fahrenheit) celsius * 9 / 5 + 32 else celsius).roundToInt()}°"
}

class TodayGlanceWidget : CatalogWidget("today_glance") {
    @Composable
    override fun Body(f: Face) {
        val events = Event.upcoming(f.context)
        val weather = Weather.read(f.prefs, "")
        if (f.wide) {
            Row(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
                Column {
                    Clock(f, "EEE", sizeSp = 13, tone = Clocks.ACCENT)
                    Clock(f, "d", sizeSp = 46)
                    Clock(f, "MMMM", sizeSp = 12, tone = Clocks.MUTED)
                }
                Spacer(GlanceModifier.width(16.dp))
                NextEvent(f, events, GlanceModifier.defaultWeight())
                if (weather != null) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Glyph(weather.icon, f.accent, 26, weather.condition)
                        Line(degrees(f, weather.tempC), f.palette.fg, 22)
                    }
                }
            }
        } else {
            Column(GlanceModifier.fillMaxSize()) {
                Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Clock(f, "EEE d", sizeSp = 14, tone = Clocks.ACCENT)
                    Spacer(GlanceModifier.defaultWeight())
                    if (weather != null) Line(degrees(f, weather.tempC), f.palette.fg, 15)
                }
                Spacer(GlanceModifier.defaultWeight())
                NextEvent(f, events)
            }
        }
    }

    @Composable
    private fun NextEvent(f: Face, events: List<Event>?, modifier: GlanceModifier = GlanceModifier) {
        val event = events?.let(Event::next)
        Column(modifier) {
            Line("Next event", f.palette.muted, 12)
            Line(
                when {
                    events == null -> "Open the app to connect your calendar"
                    event == null -> "Nothing coming up"
                    else -> event.title
                },
                f.palette.fg,
                if (events == null) 13 else 15,
                maxLines = 2,
            )
            if (event != null) Line(event.whenLabel(), f.palette.muted, 12)
        }
    }
}

class AgendaWidgetReceiver : CatalogWidgetReceiver<AgendaWidget>(AgendaWidget())

class AgendaWidget : CatalogWidget("agenda") {
    @Composable
    override fun Body(f: Face) {
        val events = Event.upcoming(f.context)
        if (events == null) {
            Prompt(f, R.drawable.ic_w_event, "Your agenda", "Open the app to connect your calendar.")
            return
        }
        if (events.isEmpty()) {
            Prompt(f, R.drawable.ic_w_event, "Nothing coming up", "The next two weeks are clear.")
            return
        }
        Column(GlanceModifier.fillMaxSize()) {
            Clock(f, if (f.wide) "EEEE d MMMM" else "EEE d", sizeSp = 13, tone = Clocks.ACCENT)
            Spacer(GlanceModifier.height(4.dp))
            for (event in events.take(if (f.tall) 6 else 2)) EventRow(f, event)
        }
    }
}

@Composable
private fun EventRow(f: Face, event: Event) = Row(
    GlanceModifier.fillMaxWidth().padding(vertical = 3.dp),
    verticalAlignment = Alignment.CenterVertically,
) {
    Box(GlanceModifier.size(4.dp, 28.dp).cornerRadius(2.dp).background(f.accent)) {}
    Spacer(GlanceModifier.width(9.dp))
    Column(GlanceModifier.defaultWeight()) {
        Line(event.title, f.palette.fg, 14)
        Line(event.whenLabel(), f.palette.muted, 11)
    }
}

class MonthCalendarWidgetReceiver :
    CatalogWidgetReceiver<MonthCalendarWidget>(MonthCalendarWidget())

class MonthCalendarWidget : CatalogWidget("month_calendar") {
    @Composable
    override fun Body(f: Face) {
        val today = LocalDate.now()
        if (!f.tall) {
            Row(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
                Column {
                    Clock(f, "EEEE", sizeSp = 13, tone = Clocks.ACCENT)
                    Clock(f, "d", sizeSp = 48)
                    Clock(f, "MMMM", sizeSp = 13, tone = Clocks.MUTED)
                }
                if (f.wide) {
                    Spacer(GlanceModifier.width(18.dp))
                    Column(GlanceModifier.defaultWeight()) {
                        val events = Event.upcoming(f.context)
                        when {
                            events == null ->
                                Line("Open the app to connect your calendar", f.palette.muted, 12, maxLines = 2)
                            events.isEmpty() -> Line("Nothing coming up", f.palette.muted, 13)
                            else -> for (event in events.take(2)) EventRow(f, event)
                        }
                    }
                }
            }
            return
        }
        val month = YearMonth.from(today)
        val busy = HashSet<LocalDate>()
        for (event in Event.between(f.context, month.atDay(1), month.atEndOfMonth().plusDays(1)).orEmpty()) {
            var day = maxOf(event.startDate(), month.atDay(1))
            while (day <= minOf(event.lastDate(), month.atEndOfMonth())) {
                busy += day
                day = day.plusDays(1)
            }
        }
        val lead = month.atDay(1).dayOfWeek.value - 1
        val rows = (lead + month.lengthOfMonth() + 6) / 7
        Column(GlanceModifier.fillMaxSize()) {
            Clock(f, "MMMM yyyy", sizeSp = 15)
            Spacer(GlanceModifier.height(4.dp))
            Row(GlanceModifier.fillMaxWidth()) {
                for (day in DayOfWeek.entries) {
                    Line(
                        day.name.take(1),
                        f.palette.muted,
                        11,
                        GlanceModifier.defaultWeight(),
                        align = TextAlign.Center,
                    )
                }
            }
            for (row in 0 until rows) {
                Row(
                    GlanceModifier.fillMaxWidth().defaultWeight(),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    for (column in 0 until 7) {
                        val number = row * 7 + column - lead + 1
                        Box(
                            GlanceModifier.defaultWeight().fillMaxHeight(),
                            contentAlignment = Alignment.Center,
                        ) {
                            if (number in 1..month.lengthOfMonth()) {
                                Day(f, number, month.atDay(number) == today, month.atDay(number) in busy)
                            }
                        }
                    }
                }
            }
        }
    }

    @Composable
    private fun Day(f: Face, number: Int, today: Boolean, busy: Boolean) {
        val base = GlanceModifier.size(28.dp).cornerRadius(14.dp)
        Column(
            if (today) base.background(f.accent) else base,
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Line("$number", if (today) f.palette.onAccent else f.palette.fg, 12)
            if (busy) {
                Box(
                    GlanceModifier.size(4.dp).cornerRadius(2.dp)
                        .background(if (today) f.palette.onAccent else f.accent),
                ) {}
            }
        }
    }
}

class WeatherNowWidgetReceiver : CatalogWidgetReceiver<WeatherNowWidget>(WeatherNowWidget()) {
    override val fetches = true
}

/** Why a place-based widget has nothing to show, and what to do. */
@Composable
private fun NoPlace(f: Face, place: String, title: String) = if (
    place.isEmpty() && f.prefs.getString("home_place", null) == null
) {
    Prompt(f, R.drawable.ic_w_location_on, title, "Open the app to use your location or pick a city.")
} else {
    Prompt(f, R.drawable.ic_w_cloud, "No forecast yet", "It appears here once the phone is online.")
}

class WeatherNowWidget : CatalogWidget("weather_now") {
    @Composable
    override fun Body(f: Face) {
        val place = f.content.optString("place").trim()
        val weather = Weather.read(f.prefs, place)
        if (weather == null) {
            NoPlace(f, place, "Weather where you are")
            return
        }
        Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
            Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(GlanceModifier.defaultWeight()) {
                    Line(weather.name.ifEmpty { "Current location" }, f.palette.muted, 12)
                    Line(degrees(f, weather.tempC), f.palette.fg, 38)
                    Line(weather.condition, f.palette.fg, 13)
                    Line("↑${degrees(f, weather.highC)}  ↓${degrees(f, weather.lowC)}", f.palette.muted, 12)
                }
                Glyph(weather.icon, f.accent, if (f.wide) 52 else 30)
            }
            if (f.tall) {
                Spacer(GlanceModifier.height(14.dp))
                Row(GlanceModifier.fillMaxWidth()) {
                    for ((hour, temp) in weather.hours) {
                        Column(
                            GlanceModifier.defaultWeight(),
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            Line(hour, f.palette.muted, 11)
                            Line(degrees(f, temp), f.palette.fg, 15)
                        }
                    }
                }
            }
        }
    }
}

class SunMoonWidgetReceiver : CatalogWidgetReceiver<SunMoonWidget>(SunMoonWidget()) {
    override val fetches = true
}

class SunMoonWidget : CatalogWidget("sun_moon") {
    @Composable
    override fun Body(f: Face) {
        val place = f.content.optString("place").trim()
        val weather = Weather.read(f.prefs, place)
        if (weather == null || weather.sunrise.isEmpty()) {
            NoPlace(f, place, "Sunrise and sunset")
            return
        }
        Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
            Line(weather.name.ifEmpty { "Current location" }, f.palette.muted, 12)
            Spacer(GlanceModifier.height(6.dp))
            Row(GlanceModifier.fillMaxWidth()) {
                Column(GlanceModifier.defaultWeight()) {
                    Line("Sunrise", f.palette.muted, 12)
                    Line(weather.sunrise, f.palette.fg, if (f.wide) 26 else 18)
                }
                Column(GlanceModifier.defaultWeight()) {
                    Line("Sunset", f.palette.muted, 12)
                    Line(weather.sunset, f.palette.fg, if (f.wide) 26 else 18)
                }
            }
            Spacer(GlanceModifier.height(8.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Glyph(R.drawable.ic_w_nights_stay, f.accent, 18)
                Spacer(GlanceModifier.width(6.dp))
                Line(moonPhase(System.currentTimeMillis()), f.palette.fg, 13)
            }
        }
    }

    /** The same sums as moonPhase in widget_content.dart. */
    private fun moonPhase(nowMs: Long): String {
        val newMoon = 947_182_440_000L // 2000-01-06 18:14 UTC
        val month = 29.53058867
        val days = (nowMs - newMoon) / 86_400_000.0
        val phase = (days % month) / month
        return when {
            phase < 0.03 || phase > 0.97 -> "New moon"
            phase < 0.22 -> "Waxing crescent"
            phase < 0.28 -> "First quarter"
            phase < 0.47 -> "Waxing gibbous"
            phase < 0.53 -> "Full moon"
            phase < 0.72 -> "Waning gibbous"
            phase < 0.78 -> "Last quarter"
            else -> "Waning crescent"
        }
    }
}

class YearProgressWidgetReceiver :
    CatalogWidgetReceiver<YearProgressWidget>(YearProgressWidget())

class YearProgressWidget : CatalogWidget("year_progress") {
    @Composable
    override fun Body(f: Face) {
        val today = LocalDate.now()
        val ofDay = LocalTime.now().toSecondOfDay() / 86_400f
        val year = (today.dayOfYear - 1 + ofDay) / today.lengthOfYear()
        val left = today.lengthOfYear() - today.dayOfYear
        val leftLabel = if (left == 1) "1 day left" else "$left days left"
        if (!f.wide) {
            Column(
                GlanceModifier.fillMaxSize(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Ring(f, year, 74) { Line("${(year * 100).toInt()}%", f.palette.fg, 17) }
                Spacer(GlanceModifier.height(4.dp))
                Line(leftLabel, f.palette.muted, 12)
            }
            return
        }
        Column(GlanceModifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
            Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Line("${today.year}", f.palette.fg, 22, GlanceModifier.defaultWeight())
                Line(leftLabel, f.palette.muted, 12)
            }
            Spacer(GlanceModifier.height(6.dp))
            Bar(f, "Year", year)
            Bar(f, "Month", (today.dayOfMonth - 1 + ofDay) / today.lengthOfMonth())
            Bar(f, "Week", (today.dayOfWeek.value - 1 + ofDay) / 7f)
        }
    }

    @Composable
    private fun Bar(f: Face, label: String, fraction: Float) = Row(
        GlanceModifier.fillMaxWidth().padding(vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Line(label, f.palette.muted, 12, GlanceModifier.width(48.dp))
        androidx.glance.appwidget.LinearProgressIndicator(
            progress = fraction,
            modifier = GlanceModifier.defaultWeight().height(8.dp).cornerRadius(4.dp),
            color = f.accent,
            backgroundColor = f.palette.tint,
        )
        Line(
            "${(fraction * 100).toInt()}%",
            f.palette.fg,
            12,
            GlanceModifier.width(40.dp),
            align = TextAlign.End,
        )
    }
}
