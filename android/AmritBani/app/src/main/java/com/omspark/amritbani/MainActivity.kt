package com.omspark.amritbani

import android.content.Context
import android.graphics.drawable.ColorDrawable
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.data.Strings
import com.omspark.amritbani.theme.AmritBaniTheme
import com.omspark.amritbani.theme.AppTheme
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.tr

class MainActivity : ComponentActivity() {
    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(Strings.localized(base, AmritBaniApp.of(base).strings.language))
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        val app = AmritBaniApp.of(this)
        // The saved theme's window before anything draws, so the first frame has the reader's colors.
        setTheme(windowTheme(app.settings.selectedTheme))
        super.onCreate(savedInstanceState)
        edgeToEdge(app.settings.selectedTheme == "dusk")
        setContent {
            val theme = AppTheme.named(app.settings.selectedTheme)
            LaunchedEffect(theme) {
                // The splash the system draws on the next launch, before any of the app's code runs.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) splashScreen.setSplashScreenTheme(windowTheme(theme.name))
                edgeToEdge(theme.isDark)
                window.setBackgroundDrawable(ColorDrawable(theme.backgroundColor.toArgb()))
            }
            CompositionLocalProvider(LocalApp provides app, LocalAppTheme provides theme) {
                AmritBaniTheme(theme) {
                    // Step 1's check: the sets, by name. The screens come in step 3.
                    val library by loaded { app.data.library }
                    Column(Modifier.fillMaxSize().background(theme.backgroundColor).safeDrawingPadding()) {
                        Text("ਅੰਮ੍ਰਿਤ ਬਾਣੀ", fontFamily = SantLipi, fontSize = 34.sp, color = theme.primaryTextColor)
                        library?.sets?.forEach { Text(tr(it.name) + " " + tr("%lld banis", it.banis.size), color = theme.primaryTextColor) }
                    }
                }
            }
        }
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
