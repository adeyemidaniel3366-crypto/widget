package com.example.widget

import android.Manifest
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import androidx.glance.appwidget.updateAll
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import es.antonborri.home_widget.HomeWidgetPlugin
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.time.LocalDate
import java.util.Locale
import kotlin.coroutines.resume

/** The last forecast for a place, or null when there is none worth showing. */
internal class Weather(private val json: JSONObject) {
    val name: String = json.optString("name")
    val tempC = json.optDouble("temp", 0.0)
    val highC = json.optDouble("high", tempC)
    val lowC = json.optDouble("low", tempC)
    val code = json.optInt("code", 3)
    val isDay = json.optBoolean("isDay", true)
    val sunrise: String = json.optString("sunrise")
    val sunset: String = json.optString("sunset")

    /** "Now|21", "14:00|22", … */
    val hours: List<Pair<String, Double>> = json.optJSONArray("hours").strings().mapNotNull {
        val parts = it.split('|')
        parts.getOrNull(1)?.toDoubleOrNull()?.let { t -> parts[0] to t }
    }

    val icon: Int
        get() = when (code) {
            0, 1, 2 -> if (isDay) R.drawable.ic_w_wb_sunny else R.drawable.ic_w_nights_stay
            in 51..67, in 80..82 -> R.drawable.ic_w_water_drop
            in 71..77, 85, 86 -> R.drawable.ic_w_ac_unit
            in 95..99 -> R.drawable.ic_w_thunderstorm
            else -> R.drawable.ic_w_cloud
        }

    /** The same words the app uses (wmoCondition). */
    val condition: String
        get() = when (code) {
            0 -> "Clear sky"
            1, 2 -> "Partly cloudy"
            3 -> "Overcast"
            45, 48 -> "Fog"
            in 51..57 -> "Drizzle"
            in 61..67, in 80..82 -> "Rain"
            in 71..77, 85, 86 -> "Snow"
            in 95..99 -> "Thunderstorm"
            else -> "Cloudy"
        }

    companion object {
        private fun key(place: String) = "weather_data_${place.lowercase()}"

        /** Forecasts older than six hours are not "now" any more. */
        fun read(prefs: SharedPreferences, place: String, maxAgeMinutes: Int = 360): Weather? {
            val json = try {
                JSONObject(prefs.getString(key(place), null) ?: return null)
            } catch (_: Exception) {
                return null
            }
            val age = System.currentTimeMillis() - json.optLong("at")
            return if (age in 0..maxAgeMinutes * 60_000L) Weather(json) else null
        }

        fun write(prefs: SharedPreferences, place: String, json: JSONObject) {
            json.put("at", System.currentTimeMillis())
            prefs.edit().putString(key(place), json.toString()).commit()
        }
    }
}

internal fun stepsToday(prefs: SharedPreferences): Int? = try {
    val json = JSONObject(prefs.getString("steps_data", null) ?: "{}")
    if (json.optString("day") == LocalDate.now().toString()) json.optInt("steps") else null
} catch (_: Exception) {
    null
}

/** Fetches weather and steps for the widgets that are on the home screen. */
class RefreshWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        val context = applicationContext
        val prefs = HomeWidgetPlugin.getData(context)
        fun place(key: String) =
            WidgetBaseConfig.parse(prefs.getString(key, null)).content.optString("place").trim()

        val places = buildSet {
            if (placed(context, WeatherNowWidgetReceiver::class.java)) add(place("weather_now_config"))
            if (placed(context, SunMoonWidgetReceiver::class.java)) add(place("sun_moon_config"))
            if (placed(context, TodayGlanceWidgetReceiver::class.java)) add("")
        }
        for (place in places) {
            if (Weather.read(prefs, place, maxAgeMinutes = 25) != null) continue
            try {
                val at = locate(prefs, place) ?: continue
                Weather.write(prefs, place, forecast(at))
            } catch (_: Exception) {
                // Offline: the last forecast stays until it is too old.
            }
        }
        if (places.isNotEmpty()) {
            WeatherNowWidget().updateAll(context)
            SunMoonWidget().updateAll(context)
            TodayGlanceWidget().updateAll(context)
        }

        if (placed(context, StepsActivityWidgetReceiver::class.java) && mayCountSteps(context)) {
            val steps = withTimeoutOrNull(15_000) {
                suspendCancellableCoroutine<Int?> { wait ->
                    StepRecorder.readToday(context) { if (wait.isActive) wait.resume(it) }
                }
            }
            if (steps != null) {
                val json = JSONObject().put("day", LocalDate.now().toString()).put("steps", steps)
                prefs.edit().putString("steps_data", json.toString()).commit()
            }
            StepsActivityWidget().updateAll(context)
        }
        Result.success()
    }

    private class Spot(val lat: Double, val lon: Double, val name: String)

    /** The app saves where the phone is; named places are looked up once. */
    private fun locate(prefs: SharedPreferences, place: String): Spot? {
        fun spot(json: JSONObject) =
            Spot(json.getDouble("lat"), json.getDouble("lon"), json.optString("name"))
        if (place.isEmpty()) {
            return prefs.getString("home_place", null)?.let { spot(JSONObject(it)) }
        }
        val key = "geo_${place.lowercase()}"
        prefs.getString(key, null)?.let { return spot(JSONObject(it)) }
        val found = get(
            "https://geocoding-api.open-meteo.com/v1/search?count=1&format=json&name=" +
                Uri.encode(place),
        ).optJSONArray("results")?.optJSONObject(0) ?: return null
        val json = JSONObject()
            .put("lat", found.getDouble("latitude"))
            .put("lon", found.getDouble("longitude"))
            .put("name", found.optString("name", place))
        prefs.edit().putString(key, json.toString()).apply()
        return spot(json)
    }

    private fun forecast(at: Spot): JSONObject {
        // About 1 km precision: enough for weather, no more than is needed.
        val data = get(
            String.format(
                Locale.US,
                "https://api.open-meteo.com/v1/forecast?latitude=%.2f&longitude=%.2f" +
                    "&current=temperature_2m,weather_code,is_day" +
                    "&daily=temperature_2m_max,temperature_2m_min,sunrise,sunset" +
                    "&hourly=temperature_2m&forecast_days=2&timezone=auto",
                at.lat,
                at.lon,
            ),
        )
        val now = data.getJSONObject("current")
        val daily = data.getJSONObject("daily")
        val hourly = data.getJSONObject("hourly")
        val times = hourly.optJSONArray("time").strings()
        val from = now.optString("time").substringBefore(':')
        val hours = org.json.JSONArray()
        for ((i, time) in times.withIndex()) {
            if (time < from || hours.length() == 5) continue
            val label = if (hours.length() == 0) "Now" else time.substringAfter('T')
            hours.put("$label|${hourly.getJSONArray("temperature_2m").optDouble(i)}")
        }
        return JSONObject()
            .put("name", at.name)
            .put("temp", now.getDouble("temperature_2m"))
            .put("code", now.optInt("weather_code"))
            .put("isDay", now.optInt("is_day", 1) == 1)
            .put("high", daily.getJSONArray("temperature_2m_max").getDouble(0))
            .put("low", daily.getJSONArray("temperature_2m_min").getDouble(0))
            .put("sunrise", daily.getJSONArray("sunrise").getString(0).substringAfter('T'))
            .put("sunset", daily.getJSONArray("sunset").getString(0).substringAfter('T'))
            .put("hours", hours)
    }

    private fun get(url: String): JSONObject {
        val http = URL(url).openConnection() as HttpURLConnection
        http.connectTimeout = 8_000
        http.readTimeout = 8_000
        return try {
            JSONObject(http.inputStream.bufferedReader().use { it.readText() })
        } finally {
            http.disconnect()
        }
    }

    companion object {
        fun enqueue(context: Context) = WorkManager.getInstance(context).enqueueUniqueWork(
            "widget-refresh",
            ExistingWorkPolicy.KEEP,
            OneTimeWorkRequestBuilder<RefreshWorker>().build(),
        )

        internal fun mayCountSteps(context: Context) = Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            context.granted(Manifest.permission.ACTIVITY_RECOGNITION)

        private fun placed(context: Context, receiver: Class<*>) = AppWidgetManager
            .getInstance(context)
            .getAppWidgetIds(ComponentName(context, receiver))
            .isNotEmpty()
    }
}
