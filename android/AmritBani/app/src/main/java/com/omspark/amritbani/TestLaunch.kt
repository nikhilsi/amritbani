package com.omspark.amritbani

import android.content.Intent
import com.omspark.amritbani.logic.Hukamnama
import com.omspark.amritbani.ui.Route

/**
 * Launch options for tests and screenshots, in debug builds only, as the iPhone's "-AB" ones. For example:
 * `adb shell am start -n com.omspark.amritbani.debug/com.omspark.amritbani.MainActivity --es open bani:2 --es theme dusk`
 */
object TestLaunch {
    /** What to search for on Home, once. */
    var query: String? = null
    /** Seconds into the bani or page being opened to play from, once. */
    var play: Double? = null
    /** Streams and downloads come from here instead, such as an address that can't answer. */
    var baseUrl: String? = null
    /** A file of 16 kHz mono 16-bit sound to hear in place of the microphone. */
    var listenFile: String? = null
    /** The next recording saved finds no room, as on a full phone, once. */
    var failNextSave = false

    fun apply(app: AmritBaniApp, intent: Intent) {
        fun extra(key: String): String? = intent.getStringExtra(key)
        extra("language")?.let(app::changeLanguage)
        val settings = app.settings
        extra("theme")?.let { settings.selectedTheme = it }
        extra("size")?.let { settings.fontSize = it.toFloat() }
        extra("onboarding")?.let { settings.hasSeenOnboarding = it == "seen" }
        extra("favorites")?.let { settings.favoriteLines = it.split(",").mapNotNull(String::toIntOrNull) }
        // A date, then its first and last line IDs: "2026-12-06:30905-30925".
        extra("hukamnama")?.let {
            val (date, lines) = it.split(":")
            val (year, month, day) = date.split("-").map(String::toInt)
            val (first, last) = lines.split("-").map(String::toInt)
            app.hukamnama.pin(Hukamnama(year, month, day, (first..last).toList(), true))
        }
        query = extra("query")
        play = extra("play")?.toDoubleOrNull()
        baseUrl = extra("baseUrl")
        listenFile = extra("listenFile")
        failNextSave = extra("failNextSave") != null
    }

    /** "settings", "bani:2", "set:morning", "set-player:morning", "raag:3", "page:G:81", "page:G:819:34821" (at a line) and so on. */
    fun route(intent: Intent): Route? {
        val parts = intent.getStringExtra("open")?.split(":") ?: return null
        val n = parts.getOrNull(1)?.toIntOrNull() ?: 0
        return when (parts[0]) {
            "settings" -> Route.Settings
            "help" -> Route.Help
            "about" -> Route.About
            "character-check" -> Route.CharacterCheck
            "downloads" -> Route.Downloads
            "favorites" -> Route.Favorites
            "recordings" -> Route.MyRecordings
            "recording" -> Route.Recording(n, play = false)
            "hukamnama" -> Route.Hukamnama
            "all-banis" -> Route.AllBanis
            "raags" -> Route.Raags
            "dasam" -> Route.Dasam
            "set" -> Route.Set(parts[1])
            "set-player" -> Route.SetPlayer(parts[1])
            "bani" -> Route.Bani(n)
            "raag" -> Route.Raag(n)
            "composition" -> Route.Composition(n)
            "page" -> Route.Page(parts[1], parts[2].toInt(), parts.getOrNull(3)?.toIntOrNull())
            else -> null
        }
    }
}
