package com.omspark.amritbani

import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isEnabled
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.test.platform.app.InstrumentationRegistry
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.speech.AudioReader
import com.omspark.amritbani.speech.KirtanModelStore
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assume.assumeTrue
import org.junit.Test

/** The Google Play pictures, the same scenes as the App Store's. Runs only for scripts/android-store-screens.sh. */
class StoreScreensTest : WalkThrough() {
    private val files = app.getExternalFilesDir(null)!!
    private val folder = File(files, "store")

    private fun picture(name: String) {
        compose.waitForIdle()
        Thread.sleep(700)
        device.takeScreenshot(File(folder, "$name.png"))
    }

    private fun look(route: String?, theme: String, vararg extras: Pair<String, String>) =
        open(route, "theme" to theme, "hukamnama" to "2026-12-06:30905-30925", *extras)

    @Test fun pictures() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("store") != null)
        folder.deleteRecursively()
        folder.mkdirs()
        onMain { app.family.recordings.forEach { app.family.remove(it.track) }; app.settings.hasSeenLengthNote = true }
        if (onMain { app.model.state } != KirtanModelStore.State.Ready) {
            onMain { app.model.download() }
            waitFor("the model", 300) { app.downloads.watch(); app.model.state == KirtanModelStore.State.Ready }
        }

        look("bani:2", "parchment")
        tapPlay()
        waitFor("it plays") { playback.litRow != null }
        onMain { playback.seek(131.5) }
        waitFor("a word is lit") { playback.time > 133 && playback.litWord != null }
        picture("01-reading-parchment")
        onMain { playback.pause() }

        look(null, "sattva")
        text("Morning")
        picture("02-home-sattva")

        look(null, "dusk", "listenFile" to File(files, "test/kirtan.pcm").path)
        tag("home.findByListening").performClick()
        compose.waitUntil(110_000) { compose.onAllNodes(hasTestTag("listen.result.likely")).fetchSemanticsNodes().isNotEmpty() }
        Thread.sleep(15_000)                // the first look often has the shabad's heading; a later one, a line being sung
        picture("03-find-by-listening-dusk")
        TestLaunch.listenFile = null

        // That kirtan as a recording (#804), playing with its line and word lit.
        val kirtan = recordingOf(kirtan().readBytes())
        val shabad = app.data.shabad(8655)!!
        val recorded = onMain {
            app.family.addPending(kirtan, FamilyVoices.OfShabad(shabad.source, shabad.number, 8655), "Kirtan, Dec 31, 7:10 PM", 125.0).track.also(app.familyTiming::start)
        }
        waitFor("its lines are ready", 180) { app.family.recordings.none { it.pending } }
        look("recording:$recorded", "parchment")
        tapPlay()
        waitFor("it plays") { playback.litRow != null }
        onMain { playback.seek(10.5) }      // early, so the recording's name is still on the screen
        waitFor("a word is lit") { playback.time > 12.6 && (playback.litWord?.index ?: 0) > 0 }
        picture("03b-recording-parchment")
        onMain { playback.pause(); app.family.remove(recorded) }

        look("bani:2", "lotus")
        text("Voice:", substring = true).performClick()
        text("Add a family voice").performClick()
        tag("family.name").performTextInput("Mataji")
        text("Record now").performClick()
        text("Start").performClick()
        Thread.sleep(12_300)
        picture("04-family-voice-lotus")
        button("Close").performClick()
        text("Delete").performClick()

        // A line recited right, in the voice's own recitation of it.
        val track = onMain { app.recordings.forBani(2)!!.track }
        onMain { if (app.downloads.localFile(track) == null) app.downloads.fetchNow(track, app.data.audio.baseUrl) }
        waitFor("the recording", 90) { app.downloads.localFile(track) != null }
        val line = app.recordings.timing(track.track).first { it.passed && it.end - it.start in 3.0..8.0 && app.data.line(it.lineId)!!.r.split(" ").size > 4 }
        val sound = AudioReader(onMain { app.downloads.localFile(track)!! }, from = line.start, to = line.end).use { it.all() }
        val take = File(files, "test/take.pcm").apply { parentFile!!.mkdirs() }
        take.writeBytes(ByteBuffer.allocate(sound.size * 2).order(ByteOrder.LITTLE_ENDIAN).apply { sound.forEach { putShort((it * 32767).toInt().toShort()) } }.array())
        onMain { app.learnProgress.reached(2, line.row) }
        look("bani:2", "parchment", "listenFile" to take.path)
        text("Learning").performClick()
        compose.waitUntil(60_000) { compose.onAllNodes(hasTestTag("learn.microphone") and isEnabled()).fetchSemanticsNodes().isNotEmpty() }
        tag("learn.microphone").performClick()
        Thread.sleep(((line.end - line.start + 0.8) * 1000).toLong())
        tag("learn.microphone").performClick()
        compose.waitUntil(60_000) { compose.onAllNodes(hasText("words checked", substring = true)).fetchSemanticsNodes().isNotEmpty() }
        picture("05-learn-parchment")
        TestLaunch.listenFile = null

        look("page:G:618", "dusk")
        tapPlay()
        waitFor("the book plays") { playback.isPlaying && playback.litRow != null }
        onMain { playback.skip(40.0) }
        Thread.sleep(1500)
        waitFor("a word is lit") { playback.litWord != null && (playback.litWord?.index ?: 0) > 1 }
        picture("06-ang-dusk")
        onMain { playback.pause() }

        look(null, "parchment", "language" to "pa")
        tag("home.set.morning")
        picture("07-home-punjabi-parchment")
    }
}
