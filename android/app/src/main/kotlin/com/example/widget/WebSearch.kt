package com.example.widget

import android.app.SearchManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.speech.RecognizerIntent
import es.antonborri.home_widget.HomeWidgetPlugin

// Where the Search Bar sends a search. The app keeps the same lists in
// action_faces.dart (kSearchEngines, kGoogleApp).

internal const val GOOGLE_APP = "com.google.android.googlequicksearchbox"

/** Name and search address of each engine, by the key the app stores. */
internal val searchEngines: Map<String, Pair<String, String>> = linkedMapOf(
    "google" to ("Google" to "https://www.google.com/search?q="),
    "bing" to ("Bing" to "https://www.bing.com/search?q="),
    "duckduckgo" to ("DuckDuckGo" to "https://duckduckgo.com/?q="),
    "brave" to ("Brave" to "https://search.brave.com/search?q="),
    "ecosia" to ("Ecosia" to "https://www.ecosia.org/search?q="),
    "yahoo" to ("Yahoo" to "https://search.yahoo.com/search?p="),
)

private fun engine(key: String) = searchEngines[key] ?: searchEngines.getValue("google")

private val address =
    Regex("""^(https?://)?([\w-]+\.)+[a-z]{2,}(:\d+)?([/?#]\S*)?$""", RegexOption.IGNORE_CASE)

/** Whether [text] is a web address to open rather than words to look up. */
internal fun looksLikeAddress(text: String): Boolean = address.matches(text.trim())

/** What the Search Bar shows and where it searches, from the app's settings. */
internal data class SearchSettings(
    val engine: String = "google",
    val browser: String = "",
    val mic: Boolean = true,
    val hint: String = "",
    val accent: Int = 0xFFF0A202.toInt(),
    val mode: String = "translucent",
) {
    /** The engine's name, or Google for the Google app. */
    val engineName: String get() = if (browser == GOOGLE_APP) "Google" else engine(engine).first

    val shownHint: String get() = hint.ifEmpty { "Search $engineName" }

    companion object {
        fun from(config: WidgetBaseConfig): SearchSettings {
            val c = config.content
            // "Search widgets…" was the default before it searched the phone.
            val hint = c.optString("hint").trim().takeUnless { it == "Search widgets…" }.orEmpty()
            return SearchSettings(
                engine = c.optString("engine").takeIf { it in searchEngines } ?: "google",
                browser = c.optString("browser").trim(),
                mic = c.optBoolean("mic", true),
                hint = hint,
                accent = config.accent.toInt(),
                mode = config.mode,
            )
        }

        /** The settings saved under [key]: every Search Bar has its own. */
        fun read(context: Context, key: String?): SearchSettings = from(
            WidgetBaseConfig.parse(
                HomeWidgetPlugin.getData(context).getString(key ?: configKey("search_bar"), null),
            ),
        )
    }
}

internal fun Context.isInstalled(pkg: String): Boolean = try {
    packageManager.getPackageInfo(pkg, 0)
    true
} catch (_: PackageManager.NameNotFoundException) {
    false
}

private fun browsable(url: String) =
    Intent(Intent.ACTION_VIEW, Uri.parse(url)).addCategory(Intent.CATEGORY_BROWSABLE)

/**
 * The phone's web browsers, its default one first, then the Google app
 * when it is installed.
 */
internal fun Context.browsers(): List<Map<String, Any>> {
    val probe = browsable("https://example.com")
    val default = packageManager.resolveActivity(probe, PackageManager.MATCH_DEFAULT_ONLY)
        ?.activityInfo?.packageName
    val seen = HashSet<String>()
    val list = mutableListOf<Map<String, Any>>()
    for (info in packageManager.queryIntentActivities(probe, PackageManager.MATCH_ALL)) {
        val pkg = info.activityInfo?.packageName ?: continue
        if (pkg == packageName || pkg == GOOGLE_APP || !seen.add(pkg)) continue
        val label = info.loadLabel(packageManager)?.toString()?.trim().orEmpty().ifEmpty { pkg }
        list.add(mapOf("label" to label, "packageName" to pkg, "default" to (pkg == default)))
    }
    list.sortWith(compareBy({ it["default"] != true }, { (it["label"] as String).lowercase() }))
    if (isInstalled(GOOGLE_APP)) {
        list.add(mapOf("label" to "Google app", "packageName" to GOOGLE_APP, "default" to false))
    }
    return list
}

/** Whether the phone can turn speech into a search. */
internal fun Context.canListen(): Boolean =
    packageManager.queryIntentActivities(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH), 0)
        .isNotEmpty()

/**
 * Where a search for [query] goes: [engine] in [browser] (the default
 * browser when empty or uninstalled), or the Google app. An address
 * opens itself, and nothing typed opens the engine's home page.
 */
internal fun Context.searchIntent(query: String, engine: String, browser: String): Intent {
    val q = query.trim()
    val googleApp = browser == GOOGLE_APP && isInstalled(GOOGLE_APP)
    val intent = when {
        looksLikeAddress(q) -> browsable(if (q.contains("://")) q else "https://$q")
        googleApp && q.isEmpty() ->
            packageManager.getLaunchIntentForPackage(GOOGLE_APP)
                ?: Intent(Intent.ACTION_WEB_SEARCH).setPackage(GOOGLE_APP)
        googleApp ->
            Intent(Intent.ACTION_WEB_SEARCH).setPackage(GOOGLE_APP).putExtra(SearchManager.QUERY, q)
        else -> {
            val base = engine(engine).second
            val home = Uri.parse(base).let { "${it.scheme}://${it.host}/" }
            browsable(if (q.isEmpty()) home else base + Uri.encode(q))
        }
    }
    if (intent.action == Intent.ACTION_VIEW && browser != GOOGLE_APP &&
        browser.isNotEmpty() && isInstalled(browser)
    ) {
        intent.setPackage(browser)
    }
    return intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
}

/** Opens the search; if the chosen app has gone, the default browser. */
internal fun Context.runSearch(query: String, engine: String, browser: String): Boolean = try {
    startActivity(searchIntent(query, engine, browser))
    true
} catch (_: ActivityNotFoundException) {
    try {
        startActivity(searchIntent(query, engine, ""))
        true
    } catch (_: ActivityNotFoundException) {
        false
    }
}
