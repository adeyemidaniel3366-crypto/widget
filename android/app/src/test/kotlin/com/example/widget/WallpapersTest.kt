package com.example.widget

import android.app.Application
import android.app.WallpaperManager
import android.graphics.Bitmap
import android.graphics.Color
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.ByteArrayOutputStream

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class)
class WallpapersTest {
    private val context = RuntimeEnvironment.getApplication()

    /** Red, with a green middle third. */
    private fun wide() = Bitmap.createBitmap(900, 300, Bitmap.Config.ARGB_8888).also {
        it.eraseColor(Color.RED)
        for (x in 300 until 600) for (y in 0 until 300) it.setPixel(x, y, Color.GREEN)
    }

    private fun bytes() = ByteArrayOutputStream().also {
        wide().compress(Bitmap.CompressFormat.PNG, 100, it)
    }.toByteArray()

    @Test
    fun aWidePhotoFillsAnUprightScreenFromItsMiddle() {
        val filled = fillScreen(wide(), 200, 400)
        assertEquals(200 to 400, filled.width to filled.height)
        for ((x, y) in listOf(2 to 2, 197 to 2, 100 to 200, 2 to 397)) {
            assertEquals(Color.GREEN, filled.getPixel(x, y))
        }
    }

    @Test
    fun setsOnlyTheScreenAskedFor() {
        val manager = WallpaperManager.getInstance(context)
        assertTrue(applyWallpaper(context, bytes(), null, home = false, lock = true))
        assertNotNull(manager.getWallpaperFile(WallpaperManager.FLAG_LOCK))
        assertFalse(applyWallpaper(context, bytes(), null, home = false, lock = false))
        assertFalse(applyWallpaper(context, byteArrayOf(1), null, home = true, lock = true))
        assertFalse(applyWallpaper(context, null, "/nowhere.jpg", home = true, lock = true))
    }

    @Test
    @Config(sdk = [26])
    fun oldPhonesAreSentToPixabayInstead() {
        assertFalse(savePicture(context, bytes(), "photo"))
    }
}
