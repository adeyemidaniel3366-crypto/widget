package com.example.widget

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.StatFs
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private var pendingImageResult: MethodChannel.Result? = null
    private val pickImageRequestCode = 9042

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Real device information for the Quick Toggles dashboard and
        // Battery Ring preview. BatteryManager, StatFs and Build.*
        // need no runtime permission.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "material0/device_info")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceInfo" -> result.success(deviceInfo())
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "material0/actions")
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
                    else -> result.notImplemented()
                }
            }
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
        if (requestCode != pickImageRequestCode) return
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
    }

    private fun deviceInfo(): Map<String, Any?> {
        val batteryManager = getSystemService(Context.BATTERY_SERVICE) as BatteryManager

        // Capacity property first; sticky intent as a fallback for
        // devices that report unknown.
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
