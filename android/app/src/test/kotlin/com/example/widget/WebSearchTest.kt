package com.example.widget

import android.app.Application
import android.app.SearchManager
import android.content.ComponentName
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.view.inputmethod.EditorInfo
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class WebSearchTest {
    private val context = RuntimeEnvironment.getApplication()
    private val packages get() = shadowOf(context.packageManager)

    private fun install(pkg: String, label: String, browser: Boolean) {
        packages.installPackage(
            PackageInfo().apply {
                packageName = pkg
                applicationInfo = ApplicationInfo().apply {
                    packageName = pkg
                    nonLocalizedLabel = label
                }
            },
        )
        if (!browser) return
        val main = ComponentName(pkg, "$pkg.Browse")
        packages.addActivityIfNotPresent(main)
        packages.addIntentFilterForActivity(
            main,
            IntentFilter(Intent.ACTION_VIEW).apply {
                addCategory(Intent.CATEGORY_DEFAULT)
                addCategory(Intent.CATEGORY_BROWSABLE)
                addDataScheme("https")
            },
        )
    }

    private fun url(query: String, engine: String = "google", browser: String = "") =
        context.searchIntent(query, engine, browser).dataString

    @Test
    fun eachEngineSearchesForTheWords() {
        assertEquals("https://www.google.com/search?q=red%20shoes", url("red shoes"))
        assertEquals("https://www.bing.com/search?q=red%20shoes", url(" red shoes ", "bing"))
        assertEquals("https://duckduckgo.com/?q=caf%C3%A9", url("café", "duckduckgo"))
        assertEquals("https://search.brave.com/search?q=a%26b", url("a&b", "brave"))
        assertEquals("https://www.ecosia.org/search?q=trees", url("trees", "ecosia"))
        assertEquals("https://search.yahoo.com/search?p=news", url("news", "yahoo"))
        // An engine the app no longer offers falls back to Google.
        assertEquals("https://www.google.com/search?q=x", url("x", "altavista"))
    }

    @Test
    fun anAddressOpensItselfAndNothingOpensTheEngine() {
        assertEquals("https://wikipedia.org", url("wikipedia.org"))
        assertEquals("https://en.m.wikipedia.org/wiki/Lagos", url("en.m.wikipedia.org/wiki/Lagos"))
        assertEquals("http://example.com:8080/a", url("http://example.com:8080/a"))
        assertEquals("https://duckduckgo.com/", url("", "duckduckgo"))
        assertFalse(looksLikeAddress("what is example.com"))
        assertFalse(looksLikeAddress("3.14"))
        assertTrue(looksLikeAddress("news.bbc.co.uk"))
    }

    @Test
    fun goesToTheChosenBrowserOnlyWhenItIsThere() {
        install("org.mozilla.firefox", "Firefox", browser = true)
        val chosen = context.searchIntent("cats", "google", "org.mozilla.firefox")
        assertEquals("org.mozilla.firefox", chosen.`package`)
        assertEquals(Intent.ACTION_VIEW, chosen.action)
        assertTrue(chosen.flags and Intent.FLAG_ACTIVITY_NEW_TASK != 0)
        // Uninstalled since: the phone's default browser.
        assertNull(context.searchIntent("cats", "google", "com.gone.browser").`package`)
    }

    @Test
    fun theGoogleAppSearchesItself() {
        // Not installed: Google in the browser.
        assertEquals(Intent.ACTION_VIEW, context.searchIntent("cats", "bing", GOOGLE_APP).action)
        install(GOOGLE_APP, "Google", browser = false)
        val search = context.searchIntent("cats", "bing", GOOGLE_APP)
        assertEquals(Intent.ACTION_WEB_SEARCH, search.action)
        assertEquals(GOOGLE_APP, search.`package`)
        assertEquals("cats", search.getStringExtra(SearchManager.QUERY))
        // An address still opens in a browser.
        assertEquals("https://example.com", context.searchIntent("example.com", "", GOOGLE_APP).dataString)
    }

    @Test
    fun listsTheBrowsersAndTheGoogleApp() {
        install("org.mozilla.firefox", "Firefox", browser = true)
        install("com.brave.browser", "Brave", browser = true)
        install(GOOGLE_APP, "Google", browser = false)
        val list = context.browsers()
        assertEquals(listOf("Brave", "Firefox", "Google app"), list.map { it["label"] })
        assertEquals(GOOGLE_APP, list.last()["packageName"])
    }

    @Test
    fun settingsComeFromTheApp() {
        val saved = JSONObject().put("accent", 0xFF2F6DB5L).put("mode", "oled").put(
            "content",
            JSONObject().put("engine", "duckduckgo").put("browser", "x.y").put("mic", false),
        )
        val settings = SearchSettings.from(WidgetBaseConfig.parse(saved.toString()))
        assertEquals("Search DuckDuckGo", settings.shownHint)
        assertEquals("x.y", settings.browser)
        assertFalse(settings.mic)
        assertEquals(0xFF2F6DB5.toInt(), settings.accent)
        assertEquals("Search Google", SearchSettings(browser = GOOGLE_APP, engine = "bing").shownHint)
        assertEquals("Find", SearchSettings(hint = "Find").shownHint)
        // Old default, and nothing saved yet.
        val old = JSONObject().put("content", JSONObject().put("hint", "Search widgets…"))
        assertEquals("Search Google", SearchSettings.from(WidgetBaseConfig.parse(old.toString())).shownHint)
        assertEquals("Search Google", SearchSettings.read(context, null).shownHint)
    }

    @Test
    fun theSearchBoxSendsWhatIsTyped() {
        HomeWidgetPlugin.getData(context).edit().putString(
            "search_bar_config",
            JSONObject().put("content", JSONObject().put("engine", "bing")).toString(),
        ).commit()
        val box = Robolectric.buildActivity(
            SearchActivity::class.java,
            Intent(context, SearchActivity::class.java).setAction(SearchActivity.ACTION_TYPE),
        ).setup().get()
        assertEquals("Search Bing", box.field.hint.toString())
        box.field.setText("weather lagos")
        box.field.onEditorAction(EditorInfo.IME_ACTION_SEARCH)
        val opened = shadowOf(box).nextStartedActivity
        assertEquals("https://www.bing.com/search?q=weather%20lagos", opened.dataString)
        assertTrue(box.isFinishing)
    }
}
