package com.example.widget

import android.app.Activity
import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.speech.RecognizerIntent
import android.text.InputType
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowInsets
import android.view.WindowManager
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

/**
 * The box the Search Bar widget opens: type or speak, and the search goes
 * to the engine and browser chosen in the app. Plain Android views, so it
 * opens at once instead of waiting for Flutter to start.
 */
class SearchActivity : Activity() {
    private lateinit var settings: SearchSettings
    internal lateinit var field: EditText

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        settings = SearchSettings.read(this, intent.getStringExtra(EXTRA_CONFIG))
        val night = resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES
        val dark = when (settings.mode) {
            "white" -> false
            "oled" -> true
            else -> night
        }
        val fg = if (dark) 0xFFF4F1EA.toInt() else 0xFF1C1B19.toInt()
        val muted = (fg and 0x00FFFFFF) or 0xA6000000.toInt()
        val card = when {
            settings.mode == "oled" -> 0xFF000000.toInt()
            dark -> 0xFF1E2024.toInt()
            else -> 0xFFFFFFFF.toInt()
        }
        val accent = ColorStateList.valueOf(settings.accent)

        field = EditText(this).apply {
            hint = settings.shownHint
            setTextColor(fg)
            setHintTextColor(muted)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
            background = null
            isSingleLine = true
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_AUTO_CORRECT
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            setPadding(dp(12), 0, dp(12), 0)
            setOnEditorActionListener { _, action, event ->
                val enter = event?.keyCode == KeyEvent.KEYCODE_ENTER &&
                    event.action == KeyEvent.ACTION_DOWN
                if (action == EditorInfo.IME_ACTION_SEARCH || enter) {
                    search(text.toString())
                    true
                } else {
                    false
                }
            }
        }
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            minimumHeight = dp(56)
            setPadding(dp(14), 0, dp(6), 0)
            addView(icon(R.drawable.ic_w_search, accent, "Search").apply { isClickable = false })
            addView(field, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
            if (settings.mic && canListen()) {
                addView(
                    icon(R.drawable.ic_w_mic, accent, "Voice search").apply {
                        setOnClickListener { listen() }
                    },
                )
            }
        }
        val where = TextView(this).apply {
            text = whereLabel()
            setTextColor(muted)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            setPadding(dp(52), 0, dp(16), dp(12))
        }
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply {
                setColor(card)
                cornerRadius = dp(28).toFloat()
            }
            elevation = dp(6).toFloat()
            isClickable = true // Taps on the panel stay here.
            addView(row)
            addView(where)
        }
        val root = FrameLayout(this).apply {
            setBackgroundColor(0x66000000)
            setOnClickListener { finish() }
            addView(
                panel,
                FrameLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT, Gravity.TOP).apply {
                    setMargins(dp(12), dp(12), dp(12), 0)
                },
            )
            setOnApplyWindowInsetsListener { view, insets ->
                val top = if (Build.VERSION.SDK_INT >= 30) {
                    insets.getInsets(WindowInsets.Type.systemBars()).top
                } else {
                    @Suppress("DEPRECATION")
                    insets.systemWindowInsetTop
                }
                view.setPadding(0, top, 0, 0)
                insets
            }
        }
        setContentView(root)
        window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_VISIBLE)
        field.requestFocus()
        if (savedInstanceState == null && intent?.action == ACTION_VOICE) listen()
    }

    private fun whereLabel(): String {
        if (settings.browser == GOOGLE_APP && isInstalled(GOOGLE_APP)) return "In the Google app"
        val chosen = settings.browser.takeIf { it.isNotEmpty() && isInstalled(it) }
        val browser = chosen?.let {
            try {
                packageManager.getApplicationLabel(packageManager.getApplicationInfo(it, 0))
            } catch (_: Exception) {
                null
            }
        }
        return if (browser == null) {
            "${settings.engineName} in your browser"
        } else {
            "${settings.engineName} in $browser"
        }
    }

    private fun icon(res: Int, tint: ColorStateList, label: String) = ImageView(this).apply {
        setImageResource(res)
        imageTintList = tint
        contentDescription = label
        setPadding(dp(8), dp(8), dp(8), dp(8))
        layoutParams = LinearLayout.LayoutParams(dp(40), dp(40))
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun search(text: String) {
        runSearch(text, settings.engine, settings.browser)
        finish()
    }

    private fun listen() {
        val speech = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_WEB_SEARCH)
            .putExtra(RecognizerIntent.EXTRA_PROMPT, settings.shownHint)
        try {
            startActivityForResult(speech, VOICE)
        } catch (_: Exception) {
            // Nothing can listen: typing still works.
        }
    }

    @Deprecated("Activity results through the framework Activity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != VOICE || resultCode != RESULT_OK) return
        val heard = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
        if (!heard.isNullOrBlank()) search(heard)
    }

    companion object {
        const val ACTION_TYPE = "com.example.widget.action.SEARCH"
        const val ACTION_VOICE = "com.example.widget.action.VOICE_SEARCH"

        /** Where the tapped Search Bar keeps its settings. */
        const val EXTRA_CONFIG = "config"
        private const val VOICE = 7
    }
}
