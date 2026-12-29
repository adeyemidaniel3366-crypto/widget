package com.example.widget

import android.service.notification.NotificationListenerService

/**
 * Enables MediaSessionManager.getActiveSessions() for the Now Playing
 * widget when the user grants Notification Access in-context.
 */
class MediaNotificationListener : NotificationListenerService()
