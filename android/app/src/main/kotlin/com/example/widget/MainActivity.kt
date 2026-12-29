package com.example.widget

import android.Manifest
import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.camera2.CameraManager
import android.location.Location
import android.location.LocationManager
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.CalendarContract
import android.provider.ContactsContract
import android.provider.Settings
import android.view.KeyEvent
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private var pendingImageResult: MethodChannel.Result? = null
    private var pendingContactResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    private val pickImageRequestCode = 9042
    private val pickContactRequestCode = 9043
    private val permissionRequestCode = 9044

    private var torchEnabled = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "material0/device_info")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceInfo" -> result.success(deviceInfo())
                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, "material0/actions")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "dialPhone" -> {
                        val phone = call.argument<String>("phone")?.trim().orEmpty()
                        result.success(launchUriIntent(Intent.ACTION_DIAL, "tel:$phone"))
                    }
                    "sendSms" -> {
                        val phone = call.argument<String>("phone")?.trim().orEmpty()
                        result.success(launchUriIntent(Intent.ACTION_SENDTO, "smsto:$phone"))
                    }
                    "launchApp" -> {
                        val pkg = call.argument<String>("packageName")?.trim().orEmpty()
                        val intent = if (pkg.isNotEmpty()) {
                            packageManager.getLaunchIntentForPackage(pkg)
                        } else {
                            null
                        }
                        if (intent != null) {
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "pickImage" -> {
                        if (pendingImageResult != null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        pendingImageResult = result
                        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            type = "image/*"
                            addCategory(Intent.CATEGORY_OPENABLE)
                        }
                        startActivityForResult(intent, pickImageRequestCode)
                    }
                    "pickContact" -> {
                        if (pendingContactResult != null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        pendingContactResult = result
                        val intent = Intent(
                            Intent.ACTION_PICK,
                            ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                        )
                        startActivityForResult(intent, pickContactRequestCode)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, "material0/device_data")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInstalledApps" -> result.success(installedApps())
                    "getDeviceLocation" -> result.success(deviceLocation())
                    "requestLocationPermission" ->
                        requestRuntimePermission(Manifest.permission.ACCESS_COARSE_LOCATION, result)
                    "hasNotificationAccess" -> result.success(hasNotificationAccess())
                    "openNotificationAccessSettings" -> {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                },
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "getNowPlaying" -> result.success(nowPlaying())
                    "sendMediaKey" -> {
                        val cmd = call.argument<String>("command").orEmpty()
                        result.success(sendMediaKey(cmd))
                    }
                    "getNextCalendarEvent" -> result.success(nextCalendarEvent())
                    "requestCalendarPermission" ->
                        requestRuntimePermission(Manifest.permission.READ_CALENDAR, result)
                    "getDeviceSteps" -> readDeviceSteps(result)
                    "requestActivityPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            requestRuntimePermission(Manifest.permission.ACTIVITY_RECOGNITION, result)
                        } else {
                            result.success(true)
                        }
                    }
                    "getSystemToggles" -> result.success(systemToggles())
                    "toggleTorch" -> {
                        val on = call.argument<Boolean>("on") ?: !torchEnabled
                        result.success(setTorch(on))
                    }
                    "openSystemSettings" -> {
                        val panel = call.argument<String>("panel").orEmpty()
                        result.success(openSystemSettings(panel))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestRuntimePermission(permission: String, result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.success(false)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(this, arrayOf(permission), permissionRequestCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != permissionRequestCode) return
        val callback = pendingPermissionResult
        pendingPermissionResult = null
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        callback?.success(granted)
    }

    private fun launchUriIntent(action: String, uriString: String): Boolean {
        return try {
            val intent = Intent(action, Uri.parse(uriString)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == pickImageRequestCode) {
            val callback = pendingImageResult
            pendingImageResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                callback?.success(null)
                return
            }
            try {
                val uri = data.data!!
                val dir = File(filesDir, "widget_photos").apply { mkdirs() }
                val dest = File(dir, "photo_${System.currentTimeMillis()}.jpg")
                contentResolver.openInputStream(uri)?.use { input ->
                    FileOutputStream(dest).use { output -> input.copyTo(output) }
                }
                callback?.success(dest.absolutePath)
            } catch (_: Exception) {
                callback?.success(null)
            }
        } else if (requestCode == pickContactRequestCode) {
            val callback = pendingContactResult
            pendingContactResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                callback?.success(null)
                return
            }
            try {
                val projection = arrayOf(
                    ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                    ContactsContract.CommonDataKinds.Phone.NUMBER,
                )
                contentResolver.query(data.data!!, projection, null, null, null)?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val name = cursor.getString(0)?.trim().orEmpty()
                        val phone = cursor.getString(1)?.trim().orEmpty()
                        callback?.success(mapOf("name" to name, "phone" to phone))
                        return
                    }
                }
                callback?.success(null)
            } catch (_: Exception) {
                callback?.success(null)
            }
        }
    }

    private fun installedApps(): List<Map<String, String>> {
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

    private fun deviceLocation(): Map<String, Any?>? {
        val hasCoarse = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        val hasFine = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasCoarse && !hasFine) return null

        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
        var best: Location? = null
        for (provider in lm.getProviders(true)) {
            try {
                val loc = lm.getLastKnownLocation(provider) ?: continue
                if (best == null || loc.time > best.time) best = loc
            } catch (_: SecurityException) {}
        }
        return best?.let { mapOf("latitude" to it.latitude, "longitude" to it.longitude) }
    }

    private fun hasNotificationAccess(): Boolean {
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
            ?: return false
        return flat.contains(packageName)
    }

    private fun nowPlaying(): Map<String, Any?> {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val activeFallback = audioManager?.isMusicActive ?: false
        if (hasNotificationAccess()) {
            try {
                val msm = getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager
                val component = ComponentName(this, MediaNotificationListener::class.java)
                val controllers = msm?.getActiveSessions(component).orEmpty()
                val controller = controllers.firstOrNull {
                    it.playbackState?.state == PlaybackState.STATE_PLAYING
                } ?: controllers.firstOrNull()
                if (controller != null) {
                    val meta = controller.metadata
                    val state = controller.playbackState
                    val title = meta?.getString(MediaMetadata.METADATA_KEY_TITLE)
                        ?: meta?.getString(MediaMetadata.METADATA_KEY_DISPLAY_TITLE)
                        ?: ""
                    val artist = meta?.getString(MediaMetadata.METADATA_KEY_ARTIST)
                        ?: meta?.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)
                        ?: ""
                    val durationMs = meta?.getLong(MediaMetadata.METADATA_KEY_DURATION) ?: 0L
                    val positionMs = state?.position ?: 0L
                    val playing = state?.state == PlaybackState.STATE_PLAYING
                    return mapOf(
                        "hasAccess" to true,
                        "hasSession" to title.isNotEmpty(),
                        "title" to title,
                        "artist" to artist,
                        "playing" to playing,
                        "durationSeconds" to (durationMs / 1000L).toInt().coerceAtLeast(0),
                        "positionSeconds" to (positionMs / 1000L).toInt().coerceAtLeast(0),
                    )
                }
            } catch (_: Exception) {}
        }
        return mapOf(
            "hasAccess" to hasNotificationAccess(),
            "hasSession" to false,
            "title" to "",
            "artist" to "",
            "playing" to activeFallback,
            "durationSeconds" to 0,
            "positionSeconds" to 0,
        )
    }

    private fun sendMediaKey(command: String): Boolean {
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
        val keyCode = when (command) {
            "play_pause" -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
            "previous" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            else -> return false
        }
        audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
        audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, keyCode))
        return true
    }

    private fun nextCalendarEvent(): Map<String, Any?>? {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CALENDAR)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return null
        }
        val now = System.currentTimeMillis()
        val end = now + 7L * 24L * 60L * 60L * 1000L
        val uri = CalendarContract.Instances.CONTENT_URI.buildUpon()
            .appendPath(now.toString())
            .appendPath(end.toString())
            .build()
        val projection = arrayOf(
            CalendarContract.Instances.TITLE,
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.ALL_DAY,
        )
        return try {
            contentResolver.query(
                uri,
                projection,
                null,
                null,
                "${CalendarContract.Instances.BEGIN} ASC",
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    mapOf(
                        "title" to (cursor.getString(0)?.trim().orEmpty()),
                        "startMs" to cursor.getLong(1),
                        "allDay" to (cursor.getInt(2) == 1),
                    )
                } else {
                    null
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun readDeviceSteps(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACTIVITY_RECOGNITION)
            != PackageManager.PERMISSION_GRANTED
        ) {
            result.success(null)
            return
        }
        val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        val sensor = sm?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (sm == null || sensor == null) {
            result.success(null)
            return
        }
        var replied = false
        val handler = Handler(Looper.getMainLooper())
        lateinit var listener: SensorEventListener
        listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                if (replied) return
                replied = true
                sm.unregisterListener(listener)
                result.success(event.values.firstOrNull()?.toInt())
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }
        sm.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)
        handler.postDelayed({
            if (!replied) {
                replied = true
                sm.unregisterListener(listener)
                result.success(null)
            }
        }, 1200)
    }

    private fun systemToggles(): Map<String, Any?> {
        var wifiOn: Boolean? = null
        try {
            val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            wifiOn = wm?.isWifiEnabled
        } catch (_: Exception) {}

        var dataOn: Boolean? = null
        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            val caps = cm?.getNetworkCapabilities(cm.activeNetwork)
            dataOn = caps?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) == true
        } catch (_: Exception) {}

        var locationOn: Boolean? = null
        try {
            val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
            locationOn = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                lm?.isLocationEnabled
            } else {
                true
            }
        } catch (_: Exception) {}

        return mapOf(
            "wifi" to wifiOn,
            "data" to dataOn,
            "location" to locationOn,
            "torch" to torchEnabled,
        )
    }

    private fun setTorch(on: Boolean): Boolean {
        return try {
            val cm = getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return false
            val cameraId = cm.cameraIdList.firstOrNull() ?: return false
            cm.setTorchMode(cameraId, on)
            torchEnabled = on
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openSystemSettings(panel: String): Boolean {
        val action = when (panel) {
            "wifi" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                Settings.Panel.ACTION_WIFI
            } else {
                Settings.ACTION_WIFI_SETTINGS
            }
            "bluetooth" -> Settings.ACTION_BLUETOOTH_SETTINGS
            "location" -> Settings.ACTION_LOCATION_SOURCE_SETTINGS
            "data" -> Settings.ACTION_DATA_ROAMING_SETTINGS
            else -> Settings.ACTION_SETTINGS
        }
        return try {
            startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun deviceInfo(): Map<String, Any?> {
        val batteryManager = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        var level = batteryManager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        var charging: Boolean? = null
        val sticky = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        if (sticky != null) {
            val rawLevel = sticky.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
            val scale = sticky.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
            if (level !in 0..100 && rawLevel >= 0 && scale > 0) {
                level = rawLevel * 100 / scale
            }
            val status = sticky.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
            charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
                status == BatteryManager.BATTERY_STATUS_FULL
        }
        if (charging == null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            charging = batteryManager.isCharging
        }

        var chargeMinutes: Long? = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val remainingMs = batteryManager.computeChargeTimeRemaining()
            if (remainingMs > 0) chargeMinutes = remainingMs / 60000
        }

        val stat = StatFs(Environment.getDataDirectory().path)
        val chip = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Build.SOC_MODEL
        } else {
            Build.HARDWARE
        }

        return mapOf(
            "batteryLevel" to if (level in 0..100) level else null,
            "isCharging" to charging,
            "chargeTimeRemainingMinutes" to chargeMinutes,
            "storageFreeBytes" to stat.availableBytes,
            "storageTotalBytes" to stat.totalBytes,
            "deviceModel" to Build.MODEL,
            "manufacturer" to Build.MANUFACTURER,
            "androidVersion" to Build.VERSION.RELEASE,
            "sdkInt" to Build.VERSION.SDK_INT,
            "chip" to chip
        )
    }
}
