package com.example.widget

import android.app.WallpaperManager
import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.os.Build
import android.os.Environment
import android.provider.MediaStore

/** Folder in the phone's gallery that saved photos go to. */
private const val ALBUM = "Material 0"

/**
 * Puts a photo in the phone's gallery. False on Android 9 and older,
 * where that needs access to all of the phone's files.
 */
internal fun savePicture(context: Context, bytes: ByteArray, name: String): Boolean {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
    val resolver = context.contentResolver
    val entry = ContentValues().apply {
        put(MediaStore.Images.Media.DISPLAY_NAME, "$name.jpg")
        put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
        put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/$ALBUM")
        put(MediaStore.Images.Media.IS_PENDING, 1)
    }
    val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, entry) ?: return false
    return try {
        resolver.openOutputStream(uri)!!.use { it.write(bytes) }
        // Other apps see it only once it is complete.
        val done = ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }
        resolver.update(uri, done, null, null)
        true
    } catch (_: Exception) {
        resolver.delete(uri, null, null)
        false
    }
}

/** The middle of [photo], enlarged or cropped to fill [width] x [height]. */
internal fun fillScreen(photo: Bitmap, width: Int, height: Int): Bitmap {
    val scale = maxOf(width / photo.width.toFloat(), height / photo.height.toFloat())
    val w = (width / scale).toInt().coerceIn(1, photo.width)
    val h = (height / scale).toInt().coerceIn(1, photo.height)
    val left = (photo.width - w) / 2
    val top = (photo.height - h) / 2
    return Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).also {
        Canvas(it).drawBitmap(
            photo,
            Rect(left, top, left + w, top + h),
            Rect(0, 0, width, height),
            Paint(Paint.FILTER_BITMAP_FLAG),
        )
    }
}

/** Sets a photo, from memory or from [path], as the phone's wallpaper. */
internal fun applyWallpaper(
    context: Context,
    bytes: ByteArray?,
    path: String?,
    home: Boolean,
    lock: Boolean,
): Boolean {
    val manager = WallpaperManager.getInstance(context)
    if (!manager.isWallpaperSupported || !manager.isSetWallpaperAllowed) return false
    val photo = when {
        bytes != null -> BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        path != null -> BitmapFactory.decodeFile(path)
        else -> null
    } ?: return false
    val screen = context.resources.displayMetrics
    // Held upright, whichever way the phone is turned now.
    val filled = fillScreen(
        photo,
        minOf(screen.widthPixels, screen.heightPixels),
        maxOf(screen.widthPixels, screen.heightPixels),
    )
    val where = (if (home) WallpaperManager.FLAG_SYSTEM else 0) or
        (if (lock) WallpaperManager.FLAG_LOCK else 0)
    // Android answers 0 when it did not change anything.
    return where != 0 && manager.setBitmap(filled, null, true, where) != 0
}
