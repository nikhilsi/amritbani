package com.omspark.amritbani

import android.content.Intent
import android.net.Uri
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTouchInput
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.UiDevice
import com.omspark.amritbani.speech.AudioFiles
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.speech.KirtanModelStore
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assume.assumeTrue
import org.junit.Before
import org.junit.Rule

/**
 * What the walk-through tests share. They drive the real app on an emulator, streaming real recordings, so the
 * emulator needs the internet. Run them with: scripts/android-test.sh
 */
@OptIn(ExperimentalTestApi::class)
abstract class WalkThrough {
    @get:Rule val compose = createEmptyComposeRule()
    protected val app: AmritBaniApp = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as AmritBaniApp
    protected val device: UiDevice = UiDevice.getInstance(InstrumentationRegistry.getInstrumentation())
    protected val playback get() = app.playback
    private var scenario: ActivityScenario<MainActivity>? = null

    /** Runs on the app's own thread, where the player and the downloads live. */
    protected fun <T> onMain(act: () -> T): T {
        var out: Result<T>? = null
        InstrumentationRegistry.getInstrumentation().runOnMainSync { out = runCatching(act) }
        return out!!.getOrThrow()
    }

    /** Every test starts as a new reader does, with the welcome behind them. */
    @Before fun startFresh() = onMain {
        playback.stop()
        app.settings.prefs.edit().clear().commit()
        app.changeLanguage("en")
        app.settings.hasSeenOnboarding = true
    }

    @After fun stopPlaying() {
        onMain { playback.close(); playback.stop() }
        scenario?.close()
    }

    protected fun open(route: String? = null, vararg extras: Pair<String, String>) {
        scenario?.close()
        val intent = Intent(app, MainActivity::class.java)
        if (route != null) intent.putExtra("open", route)
        extras.forEach { (key, value) -> intent.putExtra(key, value) }
        scenario = ActivityScenario.launch(intent)
    }

    protected fun waitFor(what: String, seconds: Int = 20, condition: () -> Boolean) =
        compose.waitUntil("$what, at ${onMain { "${playback.now?.title} ${playback.time.toInt()} s, playing ${playback.isPlaying}, ${playback.problem}" }}",
            seconds * 1000L) { onMain(condition) }

    protected fun text(text: String, substring: Boolean = false): SemanticsNodeInteraction {
        compose.waitUntilAtLeastOneExists(hasText(text, substring), 15_000)
        return compose.onAllNodes(hasText(text, substring)).onFirst()
    }

    protected fun button(label: String): SemanticsNodeInteraction {
        compose.waitUntilAtLeastOneExists(hasContentDescription(label), 15_000)
        return compose.onAllNodes(hasContentDescription(label)).onFirst()
    }

    /** A line of Gurbani, by the start of its Roman letters. */
    protected fun line(roman: String): SemanticsNodeInteraction {
        compose.waitUntilAtLeastOneExists(hasContentDescription(roman, substring = true), 15_000)
        return compose.onAllNodes(hasContentDescription(roman, substring = true)).onFirst()
    }

    /** Touches and holds a line on a page, once the page has gone to it. A recording's menu has the line's words too. */
    protected fun hold(roman: String) {
        val line = hasTestTag("gurbani.line") and hasContentDescription(roman, substring = true)
        compose.waitUntilAtLeastOneExists(line, 15_000)
        Thread.sleep(700)
        compose.onAllNodes(line).onFirst().performTouchInput { longClick() }
    }

    protected fun tag(tag: String): SemanticsNodeInteraction {
        compose.waitUntilAtLeastOneExists(hasTestTag(tag), 15_000)
        return compose.onAllNodes(hasTestTag(tag)).onFirst()
    }

    protected fun tapPlay() { tag("player.play").performClick() }

    protected fun exists(tag: String): Boolean = compose.onAllNodes(hasTestTag(tag)).fetchSemanticsNodes().isNotEmpty()

    /** The speech model, downloaded once for all the tests. Without the memory for it, a test that needs it is skipped. */
    protected fun needTheModel() {
        assumeTrue("a phone with enough memory", app.hasSpeech)
        if (onMain { app.model.state } == KirtanModelStore.State.Ready) return
        open()
        tag("home.findByListening").performClick()
        text("Download").performClick()
        waitFor("the model downloads", 300) { app.model.state == KirtanModelStore.State.Ready }
    }

    /** A kirtan of Ang 201 (line 8655), 16 kHz sound that scripts/android-test.sh copies over. Without it the test is skipped. */
    protected fun kirtan(): File = File(app.getExternalFilesDir(null), "test/kirtan.pcm").also { assumeTrue("scripts/android-test.sh copies it", it.exists()) }

    /** 16 kHz sound, or silence, as a file of the app's own, the way a chosen recording is brought in. */
    protected fun recordingOf(sound: ByteArray): File {
        val head = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        head.put("RIFF".toByteArray()).putInt(36 + sound.size).put("WAVEfmt ".toByteArray()).putInt(16).putShort(1).putShort(1)
            .putInt(16_000).putInt(32_000).putShort(2).putShort(16).put("data".toByteArray()).putInt(sound.size)
        val wav = File(app.cacheDir, "sound.wav").apply { writeBytes(head.array() + sound) }
        return runBlocking { AudioFiles.bringIn(app, Uri.fromFile(wav)) }!!
    }

    protected fun removeRecordings() = onMain { app.family.recordings.forEach { app.family.remove(it.track) } }

    /**
     * Three recordings to look at, with no model needed: one of a shabad with the name it was given and few lines lit, a
     * named one, and a bani's. Gives the track of the named one.
     */
    protected fun addSamples(): Int {
        removeRecordings()
        var named = 0
        for ((line, name, seconds, share) in listOf(Sample(34821, "Kirtan, Dec 31, 2:14 PM", 65, 0.3), Sample(8655, "Bhai Sarabjit Singh", 372, 0.9))) {
            val shabad = app.data.shabad(line)!!
            val sound = recordingOf(ByteArray(seconds * 32_000))
            onMain {
                val track = app.family.addPending(sound, FamilyVoices.OfShabad(shabad.source, shabad.number, line), if (share > 0.5) "Kirtan" else name, seconds.toDouble()).track
                app.family.rename(track, name)
                val rows = shabad.lines.mapIndexed { i, l -> listOf(l.id.toDouble(), i * 5.0, i * 5.0 + 5, 0.0, i.toDouble()) }
                app.family.saveTiming(track, rows, seconds.toDouble(), rows.size, rows.size, share)
                named = track
            }
        }
        val sound = recordingOf(ByteArray(61 * 32_000))
        onMain { app.family.saveTiming(app.family.addPending(sound, "Mataji", 101, "Ramkali", 61.0).track, emptyList(), 61.0, 0, 1) }
        return named
    }

    private data class Sample(val line: Int, val name: String, val seconds: Int, val share: Double)

    /** Scrolls the screen's list to a text and taps it. */
    protected fun tapInList(text: String) {
        compose.waitUntilAtLeastOneExists(hasScrollAction(), 15_000)
        compose.onAllNodes(hasScrollAction()).onFirst().performScrollToNode(hasText(text))
        text(text).performScrollTo().performClick()
    }
}
