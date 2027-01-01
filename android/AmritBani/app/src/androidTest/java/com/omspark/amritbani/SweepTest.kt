package com.omspark.amritbani

import androidx.compose.ui.test.hasScrollAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.test.platform.app.InstrumentationRegistry
import com.omspark.amritbani.speech.KirtanModelStore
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

        // Recording a shabad (#804).
        fun said(key: String, vararg args: Any) = onMain { app.strings.text(key, *args) }
        removeRecordings()
        look("recordings-empty", "recordings")
        val named = addSamples()
        look("home-recordings") { compose.onAllNodes(hasScrollAction()).onFirst().performScrollToNode(hasTestTag("home.recordings")) }
        look("recordings", "recordings")
        look("recordings-menu", "recordings") { tag("recording.menu").performClick(); Thread.sleep(500) }
        look("recordings-rename", "recordings") { tag("recording.menu").performClick(); text(said("Rename")).performClick(); Thread.sleep(1200) }
        look("recordings-remove", "recordings") { tag("recording.menu").performClick(); text(said("Remove")).performClick(); Thread.sleep(500) }
        look("recording", "recording:$named") { tapPlay(); waitFor("it plays") { playback.isPlaying && playback.time > 1 } }
        onMain { playback.stop() }
        look("recording-few-lines", "recording:${named - 1}")
        look("recording-end", "recording:${named - 1}") { compose.onNode(hasTestTag("reader")).performScrollToNode(hasText(said("Open Ang %@", 819))) }
        look("ang-with-recording", "page:G:819:34821") { Thread.sleep(500) }
        look("line-menu", "page:G:819:34821") { hold("taatee vaau"); Thread.sleep(500) }
        look("record-page", "page:G:819:34821") { hold("taatee vaau"); text(said("Record this shabad")).performClick(); Thread.sleep(700) }
        val ready = app.hasSpeech && onMain { app.model.state } == KirtanModelStore.State.Ready
        val kirtan = File(app.getExternalFilesDir(null), "test/kirtan.pcm")
        if (!ready || !kirtan.exists()) return
        open(null, "language" to language!!, "theme" to theme, "listenFile" to kirtan.path, "failNextSave" to "yes")
        tag("home.findByListening").performClick()
        compose.waitUntil(110_000) { exists("listen.record.likely") }
        picture("listen-found")
        tag("listen.record.likely").performScrollTo().performClick()
        text(said("Pause"))
        Thread.sleep(1500)
        picture("recording-kirtan")
        text(said("Pause")).performClick()
        picture("recording-paused")
        text(said("Finish")).performClick()
        text(said("Try again"))
        picture("record-unsaved")
        text(said("Try again")).performClick()
        tag("record.name")
        Thread.sleep(1500)
        picture("record-name")
        tag("record.save").performScrollTo().performClick()
        compose.waitUntil(15_000) { exists("player.bar") }
        picture("recording-saved")
        removeRecordings()
    }
}
