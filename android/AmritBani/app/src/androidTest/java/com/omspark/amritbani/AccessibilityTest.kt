package com.omspark.amritbani

import android.os.Build
import androidx.compose.ui.test.junit4.accessibility.disableAccessibilityChecks
import androidx.compose.ui.test.junit4.accessibility.enableAccessibilityChecks
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.tryPerformAccessibilityChecks
import org.junit.Assert.assertEquals
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Test

/**
 * Google's accessibility checks (touch targets, contrast, labels) on every main screen, in the theme with the faintest
 * accent and in the dark one. They need Android 14 or later.
 */
class AccessibilityTest : WalkThrough() {
    @Before fun needsAndroid14() = assumeTrue(Build.VERSION.SDK_INT >= 34)

    private fun check(theme: String) {
        val found = mutableListOf<String>()
        fun look(name: String, route: String? = null, ready: () -> Unit) {
            open(route, "theme" to theme, "favorites" to "3240,3241", "hukamnama" to "2026-12-06:30905-30925")
            ready()
            compose.waitForIdle()
            compose.enableAccessibilityChecks()
            runCatching { compose.onRoot().tryPerformAccessibilityChecks() }.onFailure { found += "$name: ${it.message?.take(700)}" }
            compose.disableAccessibilityChecks()
        }
        look("home") { text("Morning") }
        look("set", "set:morning") { text("Play all") }
        look("banis", "all-banis") { text("Japji Sahib") }
        look("granth", "raags") { text("Go to an ang") }
        look("raag", "raag:${app.data.library.raags[4].id}") { button("Ang 14") }
        look("bani", "bani:21") { text("Change length") }
        look("ang", "page:G:81") { text("Ang 81"); tag("player.play") }
        look("favorites", "favorites") { line("Ang 81") }
        look("hukamnama", "hukamnama") { text("Hukamnama from Sri Harmandir Sahib") }
        look("settings", "settings") { text("Theme") }
        look("downloads", "downloads") { text("Daily banis") }
        look("help", "help") { text("Following along") }
        look("about", "about") { text("About") }
        assertEquals(found.joinToString("\n\n"), 0, found.size)
    }

    @Test fun everyScreenInSattva() = check("sattva")
    @Test fun everyScreenInDusk() = check("dusk")
}
