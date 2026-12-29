package com.omspark.amritbani

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.isEnabled
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import com.omspark.amritbani.speech.AudioReader
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.speech.KirtanModelStore
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Test

/**
 * Find by listening, Learn and family voices, with the real model (downloaded once) and sound from files in place of the
 * microphone. The kirtan is a recording on the Mac that scripts/android-test.sh copies over; without it that test skips.
 */
class SpeechTest : WalkThrough() {
    private val files = app.getExternalFilesDir(null)!!

    @Before fun theModelIsHere() {
        assumeTrue("a phone with enough memory", app.hasSpeech)
        if (onMain { app.model.state } == KirtanModelStore.State.Ready) return
        open()
        tag("home.findByListening").performClick()
        text("Download").performClick()
        waitFor("the model downloads", 300) { app.model.state == KirtanModelStore.State.Ready }
    }

    /** A recording of the catalog, on the phone. */
    private fun recording(bani: Int, voice: Int): Pair<com.omspark.amritbani.data.AudioTrack, File> {
        val track = app.data.audio.tracks.first { it.bani == bani && it.voiceId == voice }
        onMain { if (app.downloads.localFile(track) == null) app.downloads.fetchNow(track, app.data.audio.baseUrl) }
        waitFor("the recording is here", 90) { app.downloads.localFile(track) != null }
        return track to onMain { app.downloads.localFile(track)!! }
    }

    @Test fun aKnownKirtanIsFound() {
        val kirtan = File(files, "test/kirtan.pcm")
        assumeTrue("scripts/android-test.sh copies it", kirtan.exists())
        open(null, "listenFile" to kirtan.path)
        tag("home.findByListening").performClick()
        compose.waitUntil(110_000) { compose.onAllNodes(hasTestTag("listen.result.likely")).fetchSemanticsNodes().isNotEmpty() }
        text("Ang 201").assertExists()
        tag("listen.result.likely").performScrollTo().performClick()
        text("Ang 201").assertIsDisplayed()
        tag("player.play").assertIsDisplayed()
        TestLaunch.listenFile = null
    }

    /** The voice's own line, heard back as the learner's take, is all right, and from memory it's learned. */
    @Test fun aLineRecitedRightIsLearned() {
        val (track, file) = recording(2, voice = 10)
        val lines = app.recordings.timing(track.track).filter { it.passed }
        val line = lines.first { it.end - it.start in 3.0..8.0 && app.data.line(it.lineId)!!.r.split(" ").size > 4 }
        val take = File(files, "test/take.pcm").apply { parentFile!!.mkdirs() }
        val sound = AudioReader(file, from = line.start, to = line.end).use { it.all() }
        take.writeBytes(ByteBuffer.allocate(sound.size * 2).order(ByteOrder.LITTLE_ENDIAN).apply { sound.forEach { putShort((it * 32767).toInt().toShort()) } }.array())
        onMain { app.learnProgress.reached(2, line.row) }
        open("bani:2", "listenFile" to take.path)
        text("Learning").performClick()
        fun recite() {
            compose.waitUntil(60_000) { compose.onAllNodes(hasTestTag("learn.microphone") and isEnabled()).fetchSemanticsNodes().isNotEmpty() }
            tag("learn.microphone").performClick()
            text("Listening. Tap again when you finish.").assertExists()
            Thread.sleep(((line.end - line.start + 0.8) * 1000).toLong())
            tag("learn.microphone").performClick()
        }
        recite()
        compose.waitUntil(60_000) { compose.onAllNodes(androidx.compose.ui.test.hasText("words checked", substring = true)).fetchSemanticsNodes().isNotEmpty() }
        text("All words right. Next line when you're ready.").assertExists()
        text("From memory").performScrollTo().performClick()
        text("Now from memory. Only the first letters show.").assertExists()
        recite()
        compose.waitUntil(60_000) { compose.onAllNodes(androidx.compose.ui.test.hasText("Learned", substring = true)).fetchSemanticsNodes().isNotEmpty() }
        assertTrue("the paath stayed quiet", onMain { !playback.isPlaying })
        button("Close").performClick()
        text("Learning").assertExists()
        TestLaunch.listenFile = null
    }

    /** A recitation brought in as a family voice is timed on the phone about as the catalog has it, and plays lit. */
    @Test fun aFamilyVoiceIsTimedAndLights() {
        // Giani Gurdev Singh, whose paath the iPhone follows nearly line for line too (the model trial's README).
        val (track, file) = recording(9, voice = 9)
        val family = app.family
        onMain { family.recordings.forEach { family.remove(it.track) } }
        val copy = File(app.cacheDir, "family.m4a").also { file.copyTo(it, overwrite = true) }
        val added = onMain { family.addPending(copy, "Mataji", 9, "Chaupai Sahib", track.duration!!) }
        val began = System.currentTimeMillis()
        val timed = runBlocking(kotlinx.coroutines.Dispatchers.Main) { app.familyTiming.time(added.track) }
        android.util.Log.i("AmritBani", "timed ${track.duration} s of paath in ${(System.currentTimeMillis() - began) / 1000.0} s: ${timed.lit} of ${timed.total} lines")
        val ours = onMain { family.timing(timed.track) }.filter { it.passed }.associateBy { it.row }
        val theirs = app.recordings.timing(track.track).filter { it.passed }
        // What lights must be right; a line that couldn't be followed only stays dark. The Mac's pipeline, with the same
        // model on the same recording, puts 107 of 122 lines within a second, each at the same hundredth as here.
        val both = theirs.filter { it.row in ours }
        val close = both.count { abs(ours.getValue(it.row).start - it.start) < 1.0 }
        android.util.Log.i("AmritBani", "$close of ${both.size} lit lines within a second, of ${theirs.size} in the catalog")
        assertTrue("$close of ${both.size} lit lines within a second", close > both.size * 0.85)
        assertTrue("${both.size} of ${theirs.size} lines light", both.size > theirs.size * 0.75)

        open("bani:9")
        onMain { app.settings.choose(timed.voiceId, "9") }
        tapPlay()
        waitFor("its line lights") { playback.isPlaying && FamilyVoices.isFamily(playback.now!!.track.track) && playback.litRow != null }
        text("Voice: Mataji").assertIsDisplayed()
        onMain { playback.stop(); family.remove(timed.track) }
    }

    /** Recording with the microphone, then closing: the screen asks first, and keeps nothing when told to delete. */
    @Test fun aRecordingInProgressIsntLostToATap() {
        open("bani:2")
        tag("player.play")
        text("Voice:", substring = true).performClick()
        text("Add a family voice").performClick()
        tag("family.name").performTextInput("Papaji")
        text("Record now").performClick()
        text("Start").performClick()
        text("Finish").assertExists()
        Thread.sleep(1500)
        button("Close").performClick()
        text("Delete this recording?").assertIsDisplayed()
        text("Keep recording").performClick()
        text("Pause").performClick()
        text("Resume").assertExists()
        button("Close").performClick()
        text("Delete").performClick()
        tag("player.play").assertIsDisplayed()
        assertEquals(0, onMain { app.family.recordings.count { it.name == "Papaji" } })
    }
}
