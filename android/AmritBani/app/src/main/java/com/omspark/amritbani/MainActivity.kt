package com.omspark.amritbani

import android.graphics.drawable.ColorDrawable
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalConfiguration
import com.omspark.amritbani.data.Strings
import com.omspark.amritbani.theme.AmritBaniTheme
import com.omspark.amritbani.theme.AppTheme
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppRoot
import com.omspark.amritbani.ui.LocalApp

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        val app = AmritBaniApp.of(this)
        if (BuildConfig.DEBUG && savedInstanceState == null) TestLaunch.apply(app, intent)
        // The saved theme's window before anything draws, so the first frame has the reader's colors.
        setTheme(windowTheme(app.settings.selectedTheme))
        super.onCreate(savedInstanceState)
        edgeToEdge(app.settings.selectedTheme == "dusk")
        val startAt = if (BuildConfig.DEBUG && savedInstanceState == null) TestLaunch.route(intent) else null
        setContent {
            val theme = AppTheme.named(app.settings.selectedTheme)
            LaunchedEffect(theme) {
                // The splash the system draws on the next launch, before any of the app's code runs.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) splashScreen.setSplashScreenTheme(windowTheme(theme.name))
                edgeToEdge(theme.isDark)
                window.setBackgroundDrawable(ColorDrawable(theme.backgroundColor.toArgb()))
            }
            // Dates, the screen reader and text drawing follow the app's language, not the phone's.
            val configuration = LocalConfiguration.current
            val language = app.strings.language
            val localized = remember(configuration, language) { Strings.localized(this, language) }
            CompositionLocalProvider(LocalApp provides app, LocalAppTheme provides theme,
                LocalConfiguration provides localized.resources.configuration) {
                AmritBaniTheme(theme) { AppRoot(startAt) }
            }
        }
    }

    override fun onStart() {
        super.onStart()
        AmritBaniApp.of(this).hukamnama.refresh()
        AmritBaniApp.of(this).family.load()         // the list of recordings, if it couldn't be read at launch
    }

    override fun onStop() {
        super.onStop()
        AmritBaniApp.of(this).playback.saveNow()
    }
}

/** Draws behind the system bars, with dark icons on the light themes and light icons on Dusk. */
private fun ComponentActivity.edgeToEdge(dark: Boolean) {
    val clear = android.graphics.Color.TRANSPARENT
    val style = if (dark) SystemBarStyle.dark(clear) else SystemBarStyle.light(clear, clear)
    enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
}

private fun windowTheme(name: String): Int = when (name) {
    "sattva" -> R.style.Theme_AmritBani_Sattva
    "dusk" -> R.style.Theme_AmritBani_Dusk
    "lotus" -> R.style.Theme_AmritBani_Lotus
    else -> R.style.Theme_AmritBani_Parchment
}
