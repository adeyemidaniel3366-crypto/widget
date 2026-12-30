package com.example.widget

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.net.Uri
import android.provider.CalendarContract
import android.provider.MediaStore
import android.provider.Settings
import android.provider.Telephony
import android.telecom.TelecomManager
import androidx.core.content.ContextCompat

// Reads shared by the app and the home-screen widgets.

internal fun Context.granted(permission: String): Boolean =
    ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED

/** The phone's own dialler, messages, browser and camera apps. */
internal fun Context.defaultApps(): List<Map<String, String>> {
    val packages = LinkedHashSet<String>()
    (getSystemService(Context.TELECOM_SERVICE) as? TelecomManager)
        ?.defaultDialerPackage?.let(packages::add)
    Telephony.Sms.getDefaultSmsPackage(this)?.let(packages::add)
    val intents = listOf(
        Intent(Intent.ACTION_VIEW, Uri.parse("https://example.com")),
        Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA),
        Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_GALLERY),
        Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_CALENDAR),
    )
    for (intent in intents) {
        packageManager.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY)
            ?.activityInfo?.packageName?.let(packages::add)
    }
    val launchable = installedApps().associateBy { it["packageName"] }
    return packages.mapNotNull { launchable[it] }.take(4)
}

internal fun Context.installedApps(): List<Map<String, String>> {
    val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
    val resolved = packageManager.queryIntentActivities(intent, 0)
    val seen = HashSet<String>()
    val list = mutableListOf<Map<String, String>>()
    for (info in resolved) {
        val pkg = info.activityInfo?.packageName ?: continue
        if (pkg == packageName || !seen.add(pkg)) continue
        val label = info.loadLabel(packageManager)?.toString()?.trim().orEmpty()
        if (label.isNotEmpty()) {
            list.add(mapOf("label" to label, "packageName" to pkg))
        }
    }
    list.sortBy { it["label"]?.lowercase() }
    return list
}

internal fun Context.hasNotificationAccess(): Boolean {
    val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
        ?: return false
    return flat.split(":").any { it.startsWith("$packageName/") }
}

internal fun Context.mediaController(): MediaController? {
    if (!hasNotificationAccess()) return null
    return try {
        val msm = getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager
        val component = ComponentName(this, MediaNotificationListener::class.java)
        val controllers = msm?.getActiveSessions(component).orEmpty()
        controllers.firstOrNull { it.playbackState?.state == PlaybackState.STATE_PLAYING }
            ?: controllers.firstOrNull()
    } catch (_: Exception) {
        null
    }
}

/** Calendar entries between two instants, soonest first. */
internal fun Context.calendarEvents(startMs: Long, endMs: Long): List<Map<String, Any?>>? {
    if (!granted(Manifest.permission.READ_CALENDAR) || endMs <= startMs) return null
    val uri = CalendarContract.Instances.CONTENT_URI.buildUpon()
        .appendPath(startMs.toString())
        .appendPath(endMs.toString())
        .build()
    val projection = arrayOf(
        CalendarContract.Instances.TITLE,
        CalendarContract.Instances.BEGIN,
        CalendarContract.Instances.END,
        CalendarContract.Instances.ALL_DAY,
    )
    val events = mutableListOf<Map<String, Any?>>()
    contentResolver.query(
        uri,
        projection,
        "${CalendarContract.Instances.VISIBLE} = 1",
        null,
        "${CalendarContract.Instances.BEGIN} ASC",
    )?.use { cursor ->
        while (cursor.moveToNext() && events.size < 200) {
            events += mapOf(
                "title" to cursor.getString(0)?.trim().orEmpty(),
                "startMs" to cursor.getLong(1),
                "endMs" to cursor.getLong(2),
                "allDay" to (cursor.getInt(3) == 1),
            )
        }
    }
    return events
}
