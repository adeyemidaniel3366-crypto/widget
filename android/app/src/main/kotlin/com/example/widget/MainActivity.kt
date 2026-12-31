package com.example.widget

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.app.WallpaperManager
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.ImageDecoder
import android.graphics.PixelFormat
import android.graphics.drawable.Drawable
import android.hardware.camera2.CameraManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.PlaybackState
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.os.SystemClock
import android.provider.ContactsContract
import android.provider.MediaStore
import android.provider.Settings
import android.view.KeyEvent
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.util.TimeZone
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private var pendingImageResult: MethodChannel.Result? = null
    private var pendingImageMax = 1
    private var pendingImageSide = 1600
    private var pendingContactResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    private val pickImageRequestCode = 9042
    private val pickContactRequestCode = 9043
    private val permissionRequestCode = 9044

    private val mainHandler = Handler(Looper.getMainLooper())
    private var destroyed = false
    private val torchCallback = object : CameraManager.TorchCallback() {
        override fun onTorchModeChanged(cameraId: String, enabled: Boolean) {
            Torch.sync(enabled)
        }
    }

    /** Until the app asks for it, which it does each time it is shown. */
    private var openedSlot: Map<String, Any?>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // A see-through Flutter surface, so Translucent mode can show the
        // phone's real wallpaper. Every other mode paints itself opaque.
        intent.putExtra("background_mode", "transparent")
        // Coming back from Recents must not open the same widget again.
        val fresh = savedInstanceState == null &&
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
        if (fresh) openedSlot = slotOf(intent)
        super.onCreate(savedInstanceState)
        (getSystemService(Context.CAMERA_SERVICE) as? CameraManager)
            ?.registerTorchCallback(torchCallback, mainHandler)
    }

    override fun onDestroy() {
        destroyed = true
        mainHandler.removeCallbacksAndMessages(null)
        (getSystemService(Context.CAMERA_SERVICE) as? CameraManager)
            ?.unregisterTorchCallback(torchCallback)
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        openedSlot = slotOf(intent)
    }

    /** The home-screen widget whose tap opened the app. */
    private fun slotOf(intent: Intent): Map<String, Any?>? {
        if (intent.action != Slots.ACTION_OPEN) return null
        val slot = intent.getIntExtra(Slots.EXTRA_SLOT, 0)
        if (slot == 0) return null
        return mapOf(
            "slot" to slot,
            "size" to intent.getStringExtra(Slots.EXTRA_SIZE),
            "instance" to intent.getStringExtra(Slots.EXTRA_INSTANCE),
        )
    }

    /**
     * Shows the wallpaper behind the app. This needs no permission: the
     * system draws it, the app never reads the image. Blur is best
     * effort (Android 12+ and only when the phone allows window blur).
     */
    private fun setBackdrop(enabled: Boolean, blurDp: Double): Map<String, Any?> {
        val canBlur = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            windowManager.isCrossWindowBlurEnabled
        if (enabled) {
            window.setFormat(PixelFormat.TRANSLUCENT)
            window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WALLPAPER)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SHOW_WALLPAPER)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val radius = (blurDp * resources.displayMetrics.density).toInt()
            if (enabled && canBlur && radius > 0) {
                window.addFlags(WindowManager.LayoutParams.FLAG_BLUR_BEHIND)
                window.attributes = window.attributes.apply { blurBehindRadius = radius }
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_BLUR_BEHIND)
            }
        }
        return mapOf(
            "wallpaper" to true,
            "blur" to canBlur,
            "wallpaperColor" to brightestWallpaperColor(),
        )
    }

    /** The lightest of the wallpaper's main colours, or null if unknown. */
    private fun brightestWallpaperColor(): Int? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O_MR1) return null
        return try {
            val colors = WallpaperManager.getInstance(this)
                .getWallpaperColors(WallpaperManager.FLAG_SYSTEM) ?: return null
            listOfNotNull(colors.primaryColor, colors.secondaryColor, colors.tertiaryColor)
                .maxByOrNull { it.luminance() }
                ?.toArgb()
        } catch (_: Exception) {
            null
        }
    }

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
                    "openWebPage" -> {
                        val url = call.argument<String>("url").orEmpty()
                        result.success(
                            url.startsWith("https://") && launchUriIntent(Intent.ACTION_VIEW, url),
                        )
                    }
                    "savePicture" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val name = call.argument<String>("name") ?: "photo"
                        inBackground(result) { bytes != null && savePicture(this, bytes, name) }
                    }
                    "setWallpaper" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val path = call.argument<String>("path")
                        val home = call.argument<Boolean>("home") == true
                        val lock = call.argument<Boolean>("lock") == true
                        inBackground(result) { applyWallpaper(this, bytes, path, home, lock) }
                    }
                    "pickImages" -> {
                        if (pendingImageResult != null) {
                            result.success(emptyList<String>())
                            return@setMethodCallHandler
                        }
                        val max = (call.argument<Int>("max") ?: 1).coerceIn(1, 20)
                        pendingImageResult = result
                        pendingImageMax = max
                        pendingImageSide = call.argument<Int>("maxSide") ?: 1600
                        if (!openGallery(max)) {
                            pendingImageResult = null
                            result.success(emptyList<String>())
                        }
                    }
                    "webSearch" ->
                        result.success(
                            runSearch(
                                call.argument<String>("query").orEmpty(),
                                call.argument<String>("engine").orEmpty(),
                                call.argument<String>("browser").orEmpty(),
                            ),
                        )
                    "takeOpenedSlot" -> {
                        result.success(openedSlot)
                        openedSlot = null
                    }
                    "pinWidget" -> result.success(
                        Slots.pin(
                            this,
                            call.argument<String>("size").orEmpty(),
                            call.argument<String>("instance").orEmpty(),
                        ),
                    )
                    "openVoiceSearch" -> result.success(
                        try {
                            startActivity(
                                Intent(this, SearchActivity::class.java)
                                    .setAction(SearchActivity.ACTION_VOICE),
                            )
                            true
                        } catch (_: Exception) {
                            false
                        },
                    )
                    "openMusicApp" -> result.success(openMusicApp())
                    "openAppSettings" -> result.success(
                        launchUriIntent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            "package:$packageName",
                        ),
                    )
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
                        try {
                            startActivityForResult(intent, pickContactRequestCode)
                        } catch (_: Exception) {
                            pendingContactResult = null
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, "material0/device_data")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInstalledApps" -> inBackground(result) { installedApps() }
                    "getDefaultApps" -> inBackground(result) { defaultApps() }
                    "getBrowsers" -> inBackground(result) { browsers() }
                    "canVoiceSearch" -> result.success(canListen())
                    "getAppIcon" -> {
                        val pkg = call.argument<String>("packageName").orEmpty()
                        inBackground(result) { appIcon(pkg) }
                    }
                    "getPermissionStatus" -> result.success(permissionStatus())
                    "getZoneOffsets" -> result.success(
                        zoneOffsets(call.argument<List<String>>("zones").orEmpty()),
                    )
                    "setBackdrop" -> result.success(
                        setBackdrop(
                            call.argument<Boolean>("enabled") ?: false,
                            call.argument<Double>("blur") ?: 0.0,
                        ),
                    )
                    "getDeviceLocation" -> deviceLocation(result)
                    "getPlaceName" -> {
                        val lat = call.argument<Double>("latitude") ?: 0.0
                        val lon = call.argument<Double>("longitude") ?: 0.0
                        inBackground(result) { placeName(lat, lon) }
                    }
                    "requestLocationPermission" ->
                        requestRuntimePermission(Manifest.permission.ACCESS_COARSE_LOCATION, result)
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
                    "getNowPlayingArt" -> inBackground(result) { nowPlayingArt() }
                    "sendMediaKey" -> {
                        val cmd = call.argument<String>("command").orEmpty()
                        result.success(sendMediaKey(cmd))
                    }
                    "getCalendarEvents" -> {
                        val start = call.argument<Number>("startMs")?.toLong() ?: 0L
                        val end = call.argument<Number>("endMs")?.toLong() ?: 0L
                        inBackground(result) { calendarEvents(start, end) }
                    }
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
                        val on = call.argument<Boolean>("on") ?: !Torch.on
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
            val uris = mutableListOf<Uri>()
            if (resultCode == Activity.RESULT_OK && data != null) {
                val clip = data.clipData
                if (clip != null) {
                    for (i in 0 until clip.itemCount) clip.getItemAt(i).uri?.let(uris::add)
                } else {
                    data.data?.let(uris::add)
                }
            }
            val chosen = uris.take(pendingImageMax)
            val maxSide = pendingImageSide
            // Copying full camera photos takes a moment; keep the UI free.
            thread {
                val paths = chosen.mapIndexedNotNull { i, uri -> importPhoto(uri, i, maxSide) }
                runOnUiThread { if (!destroyed) callback?.success(paths) }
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

    private fun inBackground(result: MethodChannel.Result, work: () -> Any?) {
        thread {
            val value = try {
                work()
            } catch (_: Exception) {
                null
            }
            runOnUiThread { if (!destroyed) result.success(value) }
        }
    }

    /** Opens the phone's photo picker; no storage permission needed. */
    @Suppress("DEPRECATION")
    private fun openGallery(max: Int): Boolean {
        val candidates = mutableListOf<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            candidates += Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                type = "image/*"
                if (max > 1) {
                    putExtra(
                        MediaStore.EXTRA_PICK_IMAGES_MAX,
                        max.coerceAtMost(MediaStore.getPickImagesMaxLimit()),
                    )
                }
            }
        }
        candidates += Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI)
            .setType("image/*")
            .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, max > 1)
        candidates += Intent(Intent.ACTION_GET_CONTENT)
            .setType("image/*")
            .addCategory(Intent.CATEGORY_OPENABLE)
            .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, max > 1)
        for (intent in candidates) {
            try {
                startActivityForResult(intent, pickImageRequestCode)
                return true
            } catch (_: Exception) {}
        }
        return false
    }

    /** Copies a picked photo into the app, scaled to at most [maxSide] px. */
    private fun importPhoto(uri: Uri, index: Int, maxSide: Int): String? = try {
        val dir = File(filesDir, "widget_photos").apply { mkdirs() }
        val dest = File(dir, "photo_${System.currentTimeMillis()}_$index.jpg")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val bitmap = ImageDecoder.decodeBitmap(
                ImageDecoder.createSource(contentResolver, uri),
            ) { decoder, info, _ ->
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                val longest = maxOf(info.size.width, info.size.height)
                if (longest > maxSide) {
                    decoder.setTargetSize(
                        (info.size.width * maxSide / longest).coerceAtLeast(1),
                        (info.size.height * maxSide / longest).coerceAtLeast(1),
                    )
                }
            }
            FileOutputStream(dest).use { bitmap.compress(Bitmap.CompressFormat.JPEG, 88, it) }
            dest.absolutePath
        } else {
            val copied = contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(dest).use { output -> input.copyTo(output) }
            }
            if (copied != null) dest.absolutePath else null
        }
    } catch (_: Exception) {
        null
    }

    private fun openMusicApp(): Boolean = try {
        startActivity(
            Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_MUSIC)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
        true
    } catch (_: Exception) {
        false
    }

    private fun permissionStatus(): Map<String, Boolean> = mapOf(
        "calendar" to granted(Manifest.permission.READ_CALENDAR),
        "location" to granted(Manifest.permission.ACCESS_COARSE_LOCATION),
        "activity" to (
            Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
                granted(Manifest.permission.ACTIVITY_RECOGNITION)
            ),
        "media" to hasNotificationAccess(),
    )

    /** Current UTC offsets in minutes, daylight saving included. */
    private fun zoneOffsets(zones: List<String>): Map<String, Int> {
        val now = System.currentTimeMillis()
        val known = TimeZone.getAvailableIDs().toHashSet()
        return zones.filter { it in known }
            .associateWith { TimeZone.getTimeZone(it).getOffset(now) / 60000 }
    }

    private fun appIcon(pkg: String): ByteArray? {
        if (pkg.isEmpty()) return null
        return png(packageManager.getApplicationIcon(pkg), 144)
    }

    private fun png(drawable: Drawable, size: Int): ByteArray {
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        drawable.setBounds(0, 0, size, size)
        drawable.draw(Canvas(bitmap))
        return ByteArrayOutputStream().use {
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
            it.toByteArray()
        }
    }

    /** Town or city name from the phone's own geocoder, if it has one. */
    @Suppress("DEPRECATION")
    private fun placeName(lat: Double, lon: Double): String? {
        if (!Geocoder.isPresent()) return null
        val address = Geocoder(this).getFromLocation(lat, lon, 1)?.firstOrNull()
        return address?.locality ?: address?.subAdminArea ?: address?.adminArea
    }

    /** Last known position, or a fresh coarse fix when there is none. */
    private fun deviceLocation(result: MethodChannel.Result) {
        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (lm == null || !granted(Manifest.permission.ACCESS_COARSE_LOCATION)) {
            result.success(null)
            return
        }
        var replied = false
        fun reply(location: Location?) {
            if (replied) return
            replied = true
            result.success(
                location?.let { mapOf("latitude" to it.latitude, "longitude" to it.longitude) },
            )
        }
        try {
            var best: Location? = null
            for (provider in lm.getProviders(true)) {
                val loc = try {
                    lm.getLastKnownLocation(provider)
                } catch (_: SecurityException) {
                    null
                } ?: continue
                if (best == null || loc.time > best.time) best = loc
            }
            val sixHours = 6L * 60L * 60L * 1000L
            if (best != null && System.currentTimeMillis() - best.time < sixHours) {
                reply(best)
                return
            }
            val provider = LocationManager.NETWORK_PROVIDER
            if (!lm.isProviderEnabled(provider)) {
                reply(best)
                return
            }
            val fallback = best
            val cancel = CancellationSignal()
            val listener = LocationListener { reply(it) }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                lm.getCurrentLocation(provider, cancel, mainExecutor) { reply(it ?: fallback) }
            } else {
                @Suppress("DEPRECATION")
                lm.requestSingleUpdate(provider, listener, Looper.getMainLooper())
            }
            mainHandler.postDelayed({
                if (!replied && !destroyed) {
                    cancel.cancel()
                    lm.removeUpdates(listener)
                    reply(fallback)
                }
            }, 10_000)
        } catch (_: Exception) {
            reply(null)
        }
    }

    private fun nowPlaying(): Map<String, Any?> {
        val controller = mediaController()
        val meta = controller?.metadata
        val state = controller?.playbackState
        val title = meta?.getString(MediaMetadata.METADATA_KEY_TITLE)
            ?: meta?.getString(MediaMetadata.METADATA_KEY_DISPLAY_TITLE)
            ?: ""
        val artist = meta?.getString(MediaMetadata.METADATA_KEY_ARTIST)
            ?: meta?.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)
            ?: ""
        val playing = state?.state == PlaybackState.STATE_PLAYING
        // The reported position is a snapshot; move it on to "now".
        var positionMs = state?.position ?: 0L
        if (playing && state != null && state.lastPositionUpdateTime > 0) {
            val elapsed = SystemClock.elapsedRealtime() - state.lastPositionUpdateTime
            positionMs += (elapsed * state.playbackSpeed).toLong()
        }
        val durationMs = meta?.getLong(MediaMetadata.METADATA_KEY_DURATION) ?: 0L
        val app = controller?.packageName?.let { pkg ->
            try {
                packageManager.getApplicationLabel(
                    packageManager.getApplicationInfo(pkg, 0),
                ).toString()
            } catch (_: Exception) {
                null
            }
        }
        return mapOf(
            "hasAccess" to hasNotificationAccess(),
            "hasSession" to title.isNotEmpty(),
            "title" to title,
            "artist" to artist,
            "app" to app.orEmpty(),
            "playing" to playing,
            "durationSeconds" to (durationMs / 1000L).toInt().coerceAtLeast(0),
            "positionSeconds" to (positionMs / 1000L).toInt().coerceAtLeast(0),
        )
    }

    private fun nowPlayingArt(): ByteArray? {
        val meta = mediaController()?.metadata ?: return null
        val art = meta.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART)
            ?: meta.getBitmap(MediaMetadata.METADATA_KEY_ART)
            ?: meta.getBitmap(MediaMetadata.METADATA_KEY_DISPLAY_ICON)
            ?: return null
        val longest = maxOf(art.width, art.height)
        val scaled = if (longest > 400) {
            Bitmap.createScaledBitmap(
                art,
                (art.width * 400 / longest).coerceAtLeast(1),
                (art.height * 400 / longest).coerceAtLeast(1),
                true,
            )
        } else {
            art
        }
        return ByteArrayOutputStream().use {
            scaled.compress(Bitmap.CompressFormat.JPEG, 88, it)
            it.toByteArray()
        }
    }

    private fun sendMediaKey(command: String): Boolean {
        val controls = mediaController()?.transportControls
        if (controls != null) {
            when (command) {
                "play" -> controls.play()
                "pause" -> controls.pause()
                "next" -> controls.skipToNext()
                "previous" -> controls.skipToPrevious()
                else -> return false
            }
            return true
        }
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
        val keyCode = when (command) {
            "play" -> KeyEvent.KEYCODE_MEDIA_PLAY
            "pause" -> KeyEvent.KEYCODE_MEDIA_PAUSE
            "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
            "previous" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            else -> return false
        }
        audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
        audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, keyCode))
        return true
    }

    private fun readDeviceSteps(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            !granted(Manifest.permission.ACTIVITY_RECOGNITION)
        ) {
            result.success(null)
            return
        }
        var replied = false
        fun reply(steps: Int?) {
            if (replied || destroyed) return
            replied = true
            result.success(steps)
        }
        mainHandler.postDelayed({ reply(null) }, 15_000)
        StepRecorder.readToday(this) { steps -> reply(steps) }
    }

    private fun globalSwitch(name: String): Boolean? = try {
        Settings.Global.getInt(contentResolver, name) != 0
    } catch (_: Exception) {
        null
    }

    private fun systemToggles(): Map<String, Any?> {
        var wifiOn: Boolean? = null
        try {
            val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            wifiOn = wm?.isWifiEnabled
        } catch (_: Exception) {}

        // Readable without a permission; the switch itself, not whether
        // traffic happens to use mobile data right now.
        val dataOn = globalSwitch("mobile_data")
        val bluetoothOn = globalSwitch(Settings.Global.BLUETOOTH_ON)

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
            "bluetooth" to bluetoothOn,
            "location" to locationOn,
            "torch" to Torch.on,
        )
    }

    private fun setTorch(on: Boolean): Boolean = Torch.set(this, on)

    private fun openSystemSettings(panel: String): Boolean {
        val actions = when (panel) {
            "wifi" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                listOf(Settings.Panel.ACTION_INTERNET_CONNECTIVITY, Settings.ACTION_WIFI_SETTINGS)
            } else {
                listOf(Settings.ACTION_WIFI_SETTINGS)
            }
            "bluetooth" -> listOf(Settings.ACTION_BLUETOOTH_SETTINGS)
            "location" -> listOf(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
            "data" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                listOf(
                    Settings.Panel.ACTION_INTERNET_CONNECTIVITY,
                    Settings.ACTION_DATA_USAGE_SETTINGS,
                    Settings.ACTION_DATA_ROAMING_SETTINGS,
                    Settings.ACTION_NETWORK_OPERATOR_SETTINGS,
                    Settings.ACTION_WIRELESS_SETTINGS,
                )
            } else {
                listOf(
                    Settings.ACTION_DATA_USAGE_SETTINGS,
                    Settings.ACTION_DATA_ROAMING_SETTINGS,
                    Settings.ACTION_NETWORK_OPERATOR_SETTINGS,
                    Settings.ACTION_WIRELESS_SETTINGS,
                )
            }
            else -> listOf(Settings.ACTION_SETTINGS)
        }
        for (action in actions + Settings.ACTION_SETTINGS) {
            try {
                val intent = Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (packageManager.resolveActivity(intent, 0)?.activityInfo?.exported == true ||
                    action == Settings.ACTION_SETTINGS
                ) {
                    startActivity(intent)
                    return true
                }
            } catch (_: Exception) {
                // Try next fallback
            }
        }
        return false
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
