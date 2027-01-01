package com.omspark.amritbani

import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelected
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTextClearance
import androidx.compose.ui.test.performTextInput
import com.omspark.amritbani.logic.Place
import com.omspark.amritbani.speech.FamilyVoices
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * Recording a shabad (#804), with the real model and sound from a file in place of the microphone: the iPhone's
 * walk-throughs, on Android.
 */
class RecordingTest : WalkThrough() {
    @Before fun nothingRecorded() {
        needTheModel()
        removeRecordings()
        onMain { app.family.discardUnfinished() }
    }

    @After fun noTestSound() {
        TestLaunch.listenFile = null
        TestLaunch.failNextSave = false
        device.setOrientationNatural()
    }

    /** The seconds on the recording's clock. */
    private fun clock(): Int = tag("record.clock").fetchSemanticsNode().config[SemanticsProperties.Text].single().text
        .split(":").fold(0) { all, part -> all * 60 + part.toInt() }

    private fun nameInTheBox(): String = tag("record.name").fetchSemanticsNode().config[SemanticsProperties.EditableText].text
    private fun newest(): FamilyVoices.Recording = onMain { app.family.recordings.maxBy { it.track } }

    private fun waitForTheLines() = waitFor("the lines are ready", 120) { app.family.recordings.none { it.pending } }
    private fun waitForALitLine() {
        waitFor("a line lights", 60) { playback.isPlaying && playback.litRow != null }
        compose.waitUntil(5000) { compose.onAllNodes(hasTestTag("gurbani.line") and isSelected()).fetchSemanticsNodes().size == 1 }
    }

    /** Find by listening, until the kirtan is the likely one, then Record on it. */
    private fun recordTheKirtan(vararg extras: Pair<String, String>) {
        open(null, "listenFile" to kirtan().path, *extras)
        tag("home.findByListening").performClick()
        compose.waitUntil(110_000) { exists("listen.record.likely") }
        tag("listen.record.likely").performScrollTo().performClick()
        tag("record.clock")
    }

    /**
     * At a kirtan: the shabad is found, Record goes on from what was already heard, the name is there and selected, and
     * the recording is on a screen of its own, on its ang and in My recordings.
     */
    @Test fun aKirtanThatWasFoundIsRecorded() {
        open()
        val lastBani = onMain { playback.lastBani }
        tag("home.findByListening").assertIsDisplayed()
        assertFalse("no My recordings row before the first one", exists("home.recordings"))
        recordTheKirtan()
        assertTrue("it starts with what was heard while finding the shabad: ${clock()} s", clock() >= 10)
        text("Hold your phone near the kirtan.").assertIsDisplayed()
        text("Pause").performClick()
        val paused = clock()
        Thread.sleep(2000)
        assertEquals("nothing is recorded while it's paused", paused, clock())
        text("Resume").performClick()
        text("Pause").assertExists()
        device.setOrientationLandscape()
        Thread.sleep(4000)
        assertTrue("turning the phone ends nothing", clock() > paused)
        device.setOrientationNatural()
        Thread.sleep(6000)
        text("Finish").performClick()

        assertTrue("the name is filled in, not ${nameInTheBox()}", nameInTheBox().startsWith("Kirtan, "))
        val name = tag("record.name").fetchSemanticsNode().config
        assertEquals("and selected", 0 to nameInTheBox().length, name[SemanticsProperties.TextSelectionRange].let { it.start to it.end })
        tag("record.name").performTextInput("Bhai Sarabjit Singh")
        assertEquals("typing replaces it", "Bhai Sarabjit Singh", nameInTheBox())
        tag("record.save").performClick()

        text("Bhai Sarabjit Singh").assertIsDisplayed()
        button("Play").assertIsDisplayed()
        assertFalse("it doesn't play by itself while the kirtan is going on", onMain { playback.isPlaying })
        waitForTheLines()
        val r = newest()
        assertTrue("$r", r.duration > 20 && r.litShare!! > 0.5 && app.recordings.place(r) == "Ang 201")
        tapPlay()
        waitForALitLine()
        assertTrue("a word too", onMain { playback.litWord != null })
        assertNull("it takes no saved place", onMain { playback.places.bani(0) })
        assertEquals("and Continue doesn't go on with it", lastBani, onMain { playback.saveNow(); playback.lastBani })
        tapPlay()

        compose.onNode(hasTestTag("reader")).performScrollToNode(hasText("Open Ang 201"))
        text("Open Ang 201").performClick()
        compose.waitUntil(15_000) { exists("recording.card") }
        tag("recording.card").performScrollTo().assertIsDisplayed()
        button("Home").performClick()
        tag("home.recordings").assertIsDisplayed()
    }

    /**
     * Android closes the app in the middle of a recording: what the next launch does with what's left of it. The app can't
     * be killed from in here, so its unfinished sound is put back after Delete.
     */
    @Test fun aRecordingSurvivesTheAppClosing() {
        recordTheKirtan()
        Thread.sleep(8000)
        val voices = File(app.filesDir, "Voices")
        val left = listOf("unfinished.aac", "unfinished.json").map { File(voices, it).copyTo(File(app.cacheDir, it), overwrite = true) }
        button("Close").performClick()
        text("Delete").performClick()
        left.forEach { it.copyTo(File(voices, it.name), overwrite = true) }
        runBlocking(Dispatchers.Main) { app.family.saveUnfinished(replace = false); app.familyTiming.timePending() }

        open()
        tag("home.recordings").performClick()
        text("Kirtan, ", substring = true).assertIsDisplayed()
        assertTrue("${newest()}", newest().duration > 15 && newest().unnamed)
        tag("recordings.row").performClick()
        waitForALitLine()
    }

    /** No room left as a recording is saved: it says so, keeps the recording, and Try again saves it. */
    @Test fun aSaveThatFailsKeepsTheRecording() {
        recordTheKirtan("failNextSave" to "yes")
        Thread.sleep(3000)
        text("Finish").performClick()
        text("This couldn't be saved. Try again.").assertIsDisplayed()
        assertEquals(emptyList<Any>(), onMain { app.family.recordings })
        button("Close").performClick()
        text("Delete this recording?").assertIsDisplayed()
        text("Keep recording").performClick()
        text("Try again").performClick()
        tag("record.name")
        text("sec, Ang 201", substring = true).assertIsDisplayed()
        assertTrue("all of it", newest().duration > 12)
        // Closing at the name keeps the name in the box.
        tag("record.name").performTextInput("Mataji")
        button("Close").performClick()
        text("Mataji").assertIsDisplayed()
        assertEquals("Mataji", newest().name)
    }

    /** From Home and from the heart, played from the list, renamed and removed. */
    @Test fun myRecordings() {
        val sound = recordingOf(kirtan().readBytes().copyOfRange(0, 70 * 32_000))
        val shabad = app.data.shabad(8655)!!
        onMain {
            val track = app.family.addPending(sound, FamilyVoices.OfShabad(shabad.source, shabad.number, 8655), "Kirtan", 70.0).track
            app.family.rename(track, "Mataji")
            app.familyTiming.start(track)
        }
        open()
        tag("home.recordings").performClick()
        text("My recordings")
        text("Mataji").assertIsDisplayed()
        waitForTheLines()
        compose.onAllNodes(hasText("My recordings") and isSelected())[0].assertIsSelected()
        text("Favorites").performClick()
        text("No favorites yet").assertIsDisplayed()
        compose.onAllNodes(hasText("My recordings") and androidx.compose.ui.test.hasClickAction())[0].performClick()
        tag("recording.menu").performClick()
        text("Rename").performClick()
        tag("rename.name").performTextClearance()
        tag("rename.name").performTextInput("Mataji and Kaka")
        text("Save").performClick()
        text("Mataji and Kaka").assertIsDisplayed()
        tag("recordings.row").performClick()
        waitForALitLine()
        // The voice and length of banis are nothing to it.
        onMain { app.settings.choose(10, "2") }
        Thread.sleep(500)
        assertTrue("it plays on", onMain { playback.isPlaying })
        tag("recording.menu").performClick()
        text("Remove").performClick()
        text("Remove this recording? It's deleted from this phone.").assertIsDisplayed()
        text("Remove").performClick()
        text("No recordings yet").assertIsDisplayed()
        assertNull("it isn't playing any more", onMain { playback.now })
    }

    /** A bani's recording goes on from the bani's place, in that voice. */
    @Test fun aBanisRecordingGoesOnFromItsPlace() {
        val sound = recordingOf(ByteArray(60 * 32_000))
        val rows = app.recordings.readerItems(2, null)!!.items.take(6).mapIndexed { i, item -> listOf(item.line.id.toDouble(), i * 10.0, i * 10.0 + 10, 0.0, item.baniRow!!.toDouble()) }
        val track = onMain {
            val r = app.family.addPending(sound, "Mataji", 2, "Japji Sahib", 60.0)
            app.family.saveTiming(r.track, rows, 60.0, 6, 6)
            playback.places.saveBani(2, Place(r.track, 32.0, rows[3][0].toInt(), rows[3][4].toInt()))
            r.track
        }
        open("recordings")
        text("Mataji").performClick()
        waitFor("it goes on from there") { playback.isPlaying && playback.now?.track?.track == track && playback.time in 30.0..45.0 }
        text("Voice: Mataji").assertIsDisplayed()
    }

    /** From a page: touch and hold a line, Record this shabad, and it waits for Start. Closing makes nothing. */
    @Test fun aRecordingFromAPageWaitsForStart() {
        open("page:G:819:34821")
        hold("taatee vaau")
        text("Record this shabad").performClick()
        text("Tap Start when they begin.").assertIsDisplayed()
        assertFalse("nothing is recorded yet", exists("record.clock"))
        text("Choose a recording").assertIsDisplayed()
        text("Start").assertIsDisplayed()
        button("Close").performClick()
        compose.waitUntil(5000) { compose.onAllNodes(hasText("Tap Start when they begin.")).fetchSemanticsNodes().isEmpty() }
        assertFalse(exists("recording.card"))
    }

    /** With the microphone: leaving the app pauses it, Resume goes on, and the shabad's page has its card. */
    @Test fun leavingTheAppPausesARecording() {
        open("page:G:819:34821")
        line("taatee vaau").fetchSemanticsNode().config.getOrNull(SemanticsActions.CustomActions)!!.first { it.label == "Record this shabad" }.let { onMain { it.action() } }
        text("Start").performClick()
        text("Pause").assertExists()
        text("Keep AmritBani open while you record. Leaving it or locking the phone pauses the recording.").assertIsDisplayed()
        Thread.sleep(2500)
        device.pressHome()
        Thread.sleep(6000)                  // it pauses on the way out, not when it comes back: the clock says so below
        app.startActivity(app.packageManager.getLaunchIntentForPackage(app.packageName)!!)
        text("Resume").assertIsDisplayed()
        val paused = clock()
        assertTrue("$paused s", paused in 2..4)
        text("Resume").performClick()
        text("Pause").assertExists()
        Thread.sleep(2500)
        text("Finish").performClick()
        assertTrue(nameInTheBox(), nameInTheBox().startsWith("Shabad, "))
        tag("record.save").performClick()
        compose.waitUntil(15_000) { exists("recording.card") }
        assertTrue("both parts: ${newest().duration} s", newest().duration > 4)
        waitForTheLines()
        assertEquals("silence lights nothing", 0, newest().lit)
    }
}
