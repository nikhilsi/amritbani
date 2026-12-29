package com.omspark.amritbani

import androidx.compose.ui.test.performClick
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import org.junit.Assume.assumeTrue
import org.junit.Test

/**
 * Pictures of the main screens, to look at. Not a check by itself, so it runs only when asked:
 * scripts/android-sweep.sh <language> <theme> [text size, such as 2.0]
 */
class SweepTest : WalkThrough() {
    @Test fun pictures() {
        val arguments = InstrumentationRegistry.getArguments()
        val language = arguments.getString("sweep")
        assumeTrue(language != null)
        val theme = arguments.getString("theme") ?: "parchment"
        val folder = File(app.getExternalFilesDir(null), "sweep").apply { deleteRecursively(); mkdirs() }
        var n = 0
        fun picture(name: String) {
            compose.waitForIdle()
            Thread.sleep(400)
            n += 1
            device.takeScreenshot(File(folder, "%02d-%s.png".format(n, name)))
        }
        fun look(name: String, route: String? = null, then: () -> Unit = {}) {
            open(route, "language" to language!!, "theme" to theme, "favorites" to "3240,3241", "hukamnama" to "2026-12-06:30905-30925")
            Thread.sleep(900)
            then()
            picture(name)
        }
        onMain { app.settings.hasSeenOnboarding = false }
        look("welcome")
        onMain { app.settings.hasSeenOnboarding = true }
        look("bani-playing", "bani:2") { tapPlay(); waitFor("it plays") { playback.litRow != null }; onMain { playback.seek(66.0) }; Thread.sleep(700) }
        onMain { playback.pause() }
        look("home")
        look("set", "set:morning")
        onMain { playback.stop() }
        look("bani-continue", "bani:2")
        look("length", "bani:21")
        look("options", "bani:21") { button(app.strings.text("Options")).performClick(); Thread.sleep(700) }
        look("granth", "raags")
        look("dasam", "dasam")
        look("ang", "page:G:81")
        look("favorites", "favorites")
        look("hukamnama", "hukamnama")
        look("settings", "settings")
        look("downloads", "downloads")
        look("help", "help")
        look("about", "about")
        look("listen") { tag("home.findByListening").performClick(); Thread.sleep(700) }
    }
}
