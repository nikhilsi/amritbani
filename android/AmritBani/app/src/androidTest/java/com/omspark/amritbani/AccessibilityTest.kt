package com.omspark.amritbani

import android.os.Build
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.junit4.accessibility.disableAccessibilityChecks
import androidx.compose.ui.test.junit4.accessibility.enableAccessibilityChecks
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToNode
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
            // A sheet is a window of its own, over the screen's.
            val windows = compose.onAllNodes(isRoot())
            for (i in windows.fetchSemanticsNodes().indices) {
                runCatching { windows[i].tryPerformAccessibilityChecks() }.onFailure { found += "$name: ${it.message?.take(700)}" }
            }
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
        // Recording a shabad (#804).
        removeRecordings()
        look("recordings, empty", "recordings") { text("No recordings yet") }
        val named = addSamples()
        look("home with recordings") { tag("home.recordings") }
        look("recordings", "recordings") { text("Mataji") }
        look("a recording", "recording:$named") { text("Bhai Sarabjit Singh") }
        look("ang with a recording", "page:G:819:34821") { line("taatee vaau"); compose.onNode(hasTestTag("reader")).performScrollToNode(hasTestTag("recording.card")) }
        if (app.hasSpeech) look("record a shabad", "page:G:819:34821") {
            hold("taatee vaau")
            text("Record this shabad").performClick()
            text("Start")
        }
        removeRecordings()
        assertEquals(found.joinToString("\n\n"), 0, found.size)
    }

    @Test fun everyScreenInSattva() = check("sattva")
    @Test fun everyScreenInDusk() = check("dusk")
}
