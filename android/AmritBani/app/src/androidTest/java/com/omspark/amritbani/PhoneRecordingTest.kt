package com.omspark.amritbani

import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.platform.app.InstrumentationRegistry
import com.omspark.amritbani.speech.FamilyVoices
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Test

/**
 * Recording a shabad (#804) on a real phone, through its microphone, with kirtan playing from the Mac beside it: what an
 * emulator can't show. scripts/android-phone-recording-tests.sh plays the kirtan and runs these. Skipped without it.
 */
class PhoneRecordingTest : WalkThrough() {
    @Before fun onlyOnAPhone() {
        assumeTrue("run by its script", InstrumentationRegistry.getArguments().getString("phone") == "yes")
        needTheModel()
        onMain { app.family.discardUnfinished() }
    }

    private fun clock(): Int = tag("record.clock").fetchSemanticsNode().config[SemanticsProperties.Text].single().text
        .split(":").fold(0) { all, part -> all * 60 + part.toInt() }

    private fun newest(): FamilyVoices.Recording = onMain { app.family.recordings.maxBy { it.track } }

    private fun save() {
        text("Finish").performClick()
        tag("record.save").performClick()
    }

    private fun recordTheKirtan() {
        open()
        tag("home.findByListening").performClick()
        compose.waitUntil(110_000) { exists("listen.record.likely") }
        tag("listen.record.likely").performScrollTo().performClick()
        tag("record.clock")
    }

    /** Found, recorded with what was heard before the tap, paused by leaving the app, gone on with, and played back lit. */
    @Test fun kirtanInTheRoom() {
        recordTheKirtan()
        assertTrue("with what was heard before: ${clock()} s", clock() >= 8)
        Thread.sleep(25_000)
        val left = clock()
        device.pressHome()
        Thread.sleep(6000)
        app.startActivity(app.packageManager.getLaunchIntentForPackage(app.packageName)!!)
        text("Resume")
        val paused = clock()
        assertTrue("nothing is recorded while it's away: $left s, then $paused s", paused <= left + 2)
        text("Resume").performClick()
        compose.waitUntil(12_000) { clock() > paused }
        Thread.sleep(25_000)
        save()
        val began = System.currentTimeMillis()
        waitFor("the lines are ready", 180) { app.family.recordings.none { it.pending } }
        val r = newest()
        println("PHONE timed ${r.duration.toInt()} s in ${(System.currentTimeMillis() - began) / 1000} s, $r")
        assertEquals("Ang 201", app.recordings.place(r))
        tapPlay()
        waitFor("a line lights", 60) { playback.isPlaying && playback.litRow != null }
    }

    /** Another app takes the sound in the middle, as a call does: paused, and Resume goes on in the same recording. */
    @Test fun anInterruption() {
        recordTheKirtan()
        Thread.sleep(8000)
        val manager = app.getSystemService(AudioManager::class.java)
        val call = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION).build()).setOnAudioFocusChangeListener {}.build()
        onMain { manager.requestAudioFocus(call) }
        text("Resume")
        val paused = clock()
        Thread.sleep(4000)
        assertEquals("paused", paused, clock())
        onMain { manager.abandonAudioFocusRequest(call) }
        text("Resume").performClick()
        compose.waitUntil(12_000) { clock() > paused }
        Thread.sleep(10_000)
        save()
        assertTrue("both parts: ${newest()}", newest().duration > paused + 8)
    }

    /** From a page with Start, which Android's own recorder makes. */
    @Test fun fromAPage() {
        open("page:G:201:8655")
        hold("thir ghar")
        text("Record this shabad").performClick()
        text("Start").performClick()
        compose.waitUntil(8000) { exists("record.clock") && clock() > 0 }
        Thread.sleep(25_000)
        save()
        assertTrue("${newest()}", newest().duration > 22)
    }
}
