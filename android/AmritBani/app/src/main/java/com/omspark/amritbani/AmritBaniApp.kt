package com.omspark.amritbani

import android.app.Application
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.omspark.amritbani.data.DataService
import com.omspark.amritbani.data.Strings
import com.omspark.amritbani.state.AppSettings
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob

/** One of everything the screens and the player share, for the life of the process. */
class AmritBaniApp : Application() {
    /** For work that outlives a screen. */
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    /** The texts in the app's language. */
    var strings by mutableStateOf(Strings(emptyMap(), "en"))
        private set
    lateinit var settings: AppSettings
        private set
    val data by lazy { DataService(this) }

    override fun onCreate() {
        super.onCreate()
        strings = Strings.load(this, Strings.chosen(this))
        settings = AppSettings(this, strings)
    }

    /** Another app language, chosen in Settings. The letters and translation nobody chose follow it. */
    fun changeLanguage(language: String) {
        settings.prefs.edit().putString("appLanguage", language).apply()
        strings = Strings.load(this, language)
        settings = AppSettings(this, strings)
    }

    companion object {
        fun of(context: Context): AmritBaniApp = context.applicationContext as AmritBaniApp
    }
}
