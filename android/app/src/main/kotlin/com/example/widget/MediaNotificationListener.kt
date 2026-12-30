package com.example.widget

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Enables MediaSessionManager.getActiveSessions() for the Now Playing
 * widget when the user grants Notification Access in-context. Players
 * repost their notification when the song or play state changes, which
 * is when the home-screen widget is redrawn. Other notifications are
 * ignored, and none is ever read or stored.
 */
class MediaNotificationListener : NotificationListenerService() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private var redraw: Job? = null

    override fun onNotificationPosted(sbn: StatusBarNotification?) = redrawFor(sbn)

    override fun onNotificationRemoved(sbn: StatusBarNotification?) = redrawFor(sbn)

    private fun redrawFor(sbn: StatusBarNotification?) {
        val extras = sbn?.notification?.extras ?: return
        if (!extras.containsKey(Notification.EXTRA_MEDIA_SESSION)) return
        redraw?.cancel()
        redraw = scope.launch {
            delay(500)
            redraw(applicationContext, "now_playing")
        }
    }

    override fun onDestroy() {
        redraw?.cancel()
        scope.cancel()
        super.onDestroy()
    }
}
