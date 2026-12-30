package com.omspark.amritbani

import android.content.ComponentName
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelected
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.omspark.amritbani.player.PlaybackService
import java.util.concurrent.TimeUnit
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** The core promises: the paath plays, its line lights, and it goes on from where it was. */
class PlayingTest : WalkThrough() {
    private val lit = hasTestTag("gurbani.line") and isSelected()

    private fun litLines() = compose.onAllNodes(lit).fetchSemanticsNodes().size

    @Test fun aTappedLinePlaysAndLightsAndFollowOffPutsTheLightOut() {
        open("bani:2")
        line("aadh sach jugaadh sach").performClick()
        waitFor("the line lights") { playback.isPlaying && playback.litRow != null }
        compose.waitUntil(5000) { litLines() == 1 }
        val row = onMain { playback.litRow!! }
        waitFor("the next line lights") { (playback.litRow ?: 0) > row }
        compose.onNode(lit).assertIsDisplayed()

        tag("player.follow").performClick()
        compose.waitUntil(5000) { litLines() == 0 }
        assertTrue("it plays on", onMain { playback.isPlaying })
        tag("player.follow").performClick()
        compose.waitUntil(5000) { litLines() == 1 }
        compose.onNode(lit).assertIsDisplayed()
    }

    @Test fun playGoesOnFromTheSavedPlace() {
        open("bani:4")
        tapPlay()
        waitFor("it plays") { playback.isPlaying && playback.time > 1 }
        onMain { playback.seek(200.0) }
        waitFor("the line there") { playback.playingRow != null && playback.time > 200 }
        val row = onMain { playback.playingRow }
        tapPlay()
        waitFor("it's paused") { !playback.isPlaying }
        onMain { playback.stop() }                          // as after the app was closed

        open()
        text("Continue").assertIsDisplayed()
        text("Jaap Sahib").performClick()
        text("Continue from", substring = true).assertIsDisplayed()
        tapPlay()
        waitFor("it goes on") { playback.isPlaying && playback.time > 199 }
        assertEquals(row, onMain { playback.playingRow })
    }

    @Test fun aSetGoesOnToItsNextBaniAndTheScreenFollows() {
        open("set:morning")
        text("Play all").performClick()
        waitFor("the first bani plays") { playback.isPlaying && playback.time > 0.5 }
        text("Morning · 1 of 5").assertIsDisplayed()
        onMain { playback.seek(playback.duration - 4) }
        waitFor("the second bani plays", 30) { playback.index == 1 && playback.isPlaying && playback.time > 0.5 }
        text("Morning · 2 of 5").assertIsDisplayed()
        text("ਜਾਪੁ ਸਾਹਿਬ").assertIsDisplayed()
        assertNull("a finished bani starts from the top next time", onMain { playback.places.bani(2) })
        assertEquals(4, onMain { playback.places.set("morning")?.baniId })
    }

    /** The set moved on while Favorites was open: its screen is on the bani playing when it comes back. */
    @Test fun aSetsScreenCatchesUpAfterAnotherScreen() {
        open("set-player:morning")
        tapPlay()
        waitFor("it plays") { playback.isPlaying && playback.time > 0.5 }
        button("Favorites").performClick()
        text("No favorites yet").assertIsDisplayed()
        onMain { playback.seek(playback.duration - 2) }
        waitFor("the second bani plays", 30) { playback.index == 1 && playback.isPlaying }
        button("Back").performClick()
        text("Morning · 2 of 5").assertIsDisplayed()
    }

    @Test fun afterASetEndsPlayStartsItAgain() {
        open("set-player:morning")
        tapPlay()
        waitFor("it plays") { playback.isPlaying }
        onMain { repeat(4) { playback.nextBani() }; playback.seek(playback.duration - 3) }
        waitFor("the set ends", 30) { !playback.isPlaying && playback.startsOver }
        assertNull(onMain { playback.places.set("morning") })
        tapPlay()
        waitFor("the first bani plays again") { playback.isPlaying && playback.index == 0 && playback.time > 0.5 }
        text("Morning · 1 of 5").assertIsDisplayed()
    }

    @Test fun aBookPlaysFromItsPageAndThePageTurns() {
        open("page:G:14")
        tapPlay()
        waitFor("it plays") { playback.isPlaying && playback.playingLineId != null }
        val page = onMain { app.data.index.locate(playback.playingLineId!!)!!.page }
        assertTrue("on ang 14, or its first line's lead-in on 13: $page", page in 13..14)
        // To just before the next ang's first line.
        onMain {
            val next = playback.entries.first { (app.data.index.locate(it.lineId)?.page ?: 0) == 15 && it.passed }
            playback.seek(next.start - 2)
        }
        text("Ang 15").assertIsDisplayed()
        compose.waitUntil(8000) { litLines() == 1 }
    }

    /** Continue from a line far down an ang: the page goes to it at once, not when the next line starts. */
    @Test fun thePageGoesToTheSavedLineAtOnce() {
        open("page:G:618")
        tapPlay()
        waitFor("it plays") { playback.isPlaying && playback.litRow != null }
        onMain { playback.skip(40.0); playback.pause() }
        onMain { playback.stop() }                          // as after the app was closed
        open("page:G:618")
        text("Continue from", substring = true)
        tapPlay()
        waitFor("it goes on") { playback.isPlaying && playback.litRow != null }
        onMain { playback.pause() }
        compose.waitUntil(3000) { litLines() == 1 }
        compose.onNode(lit).assertIsDisplayed()
    }

    @Test fun aLineLookedUpLeavesTheSehajPaathsPlaceAlone() {
        open("raags")
        text("Play all").performClick()
        waitFor("the Sehaj Paath plays") { playback.isPlaying && playback.isSehaj && playback.time > 1 }
        onMain { playback.pause() }
        val place = onMain { playback.places.set("sehaj.G") }
        assertNotNull(place)
        open("page:G:81")
        compose.waitUntil(15_000) { compose.onAllNodes(hasTestTag("gurbani.line")).fetchSemanticsNodes().size > 2 }
        compose.onAllNodes(hasTestTag("gurbani.line"))[2].performScrollTo().performClick()
        waitFor("the line plays") { playback.isPlaying && !playback.isSehaj && playback.time > 1 }
        onMain { playback.pause() }
        assertEquals(place, onMain { playback.places.set("sehaj.G") })
        open("raags")
        text("Continue Sehaj Paath: Ang 1").assertIsDisplayed()
    }

    @Test fun theLockScreenPlaysPausesSkipsAndStepsThroughASetOnly() {
        open("set-player:morning")
        tapPlay()
        waitFor("it plays") { playback.isPlaying && playback.time > 0.5 }
        val controller = onMain { MediaController.Builder(app, SessionToken(app, ComponentName(app, PlaybackService::class.java))).buildAsync() }.get(10, TimeUnit.SECONDS)
        try {
            onMain {
                assertEquals("Japji Sahib", controller.mediaMetadata.title)
                assertEquals("Morning", controller.mediaMetadata.albumTitle)
                assertTrue(controller.isCommandAvailable(Player.COMMAND_SEEK_TO_NEXT))
                assertFalse("nothing before the first", controller.isCommandAvailable(Player.COMMAND_SEEK_TO_PREVIOUS))
                controller.seekForward()
            }
            waitFor("15 seconds on") { playback.time > 15 }
            onMain { controller.pause() }
            waitFor("paused") { !playback.isPlaying }
            onMain { controller.play() }
            waitFor("playing") { playback.isPlaying }
            onMain { controller.seekToNext() }
            waitFor("the next bani") { playback.index == 1 && playback.isPlaying }
            waitFor("its name on the lock screen") { controller.mediaMetadata.title == "Jaap Sahib" }
            // A lesson or a recording is open over the bani.
            val holder = Any()
            onMain { playback.hold(true, holder) }
            waitFor("no next while held") { !controller.isCommandAvailable(Player.COMMAND_SEEK_TO_NEXT) }
            onMain { playback.hold(false, holder); playback.stop() }
            open("page:G:14")
            tapPlay()
            waitFor("the book plays") { playback.isPlaying && playback.isBook && playback.time > 0.5 }
            waitFor("the ang on the lock screen") { controller.mediaMetadata.title.toString().startsWith("Ang 1") }
            assertFalse("Next would skip an hour of a book", onMain { controller.isCommandAvailable(Player.COMMAND_SEEK_TO_NEXT) })
        } finally {
            onMain { controller.release() }
        }
    }

    /** Android ends the service after a long pause. Play starts it again, from the same second. */
    @Test fun playWorksAfterAndroidEndedTheService() {
        open("bani:2")
        tapPlay()
        waitFor("it plays") { playback.isPlaying && playback.time > 0.5 }
        onMain { playback.seek(100.0) }
        waitFor("it's there") { playback.time > 100.5 }
        tapPlay()
        waitFor("paused") { !playback.isPlaying }
        val at = onMain { playback.time }
        onMain { playback.close(); app.stopService(android.content.Intent(app, PlaybackService::class.java)) }
        Thread.sleep(1000)
        tapPlay()
        waitFor("it plays on") { playback.isPlaying && playback.time > at + 0.5 }
        assertTrue(onMain { playback.time } < at + 10)
    }

    @Test fun anotherVoiceCarriesOnFromTheSameLine() {
        open("bani:2")
        tapPlay()
        waitFor("it plays") { playback.isPlaying && playback.time > 0.5 }
        onMain { playback.seek(150.0) }
        waitFor("a line there") { playback.playingRow != null && playback.time > 150 }
        val (row, track) = onMain { playback.playingRow!! to playback.now!!.track.track }
        button("Options").performClick()
        val other = onMain { app.recordings.tracks.first { it.bani == 2 && "sgpc" in it.lengths && it.track != track } }
        text(other.voice).performClick()
        waitFor("the other voice plays on") { playback.now?.track?.track == other.track && playback.isPlaying && playback.time > 1 }
        val now = onMain { playback.playingRow!! }
        assertTrue("from the same line: $row, then $now", now - row in 0..3)
    }

    @Test fun withoutTheInternetItSaysSoAndPlayTriesAgain() {
        open("bani:9")
        onMain { app.downloads.removeAll(app.recordings.tracks.filter { it.bani == 9 }) }
        onMain { playback.load(app.recordings.forBani(9)!!.track, "https://127.0.0.1:9/", emptyList(), 9, "Chaupai", 0.0, autoplay = true) }
        compose.waitUntil(20_000) { compose.onAllNodes(hasText("Waiting for the internet.")).fetchSemanticsNodes().isNotEmpty() }
        waitFor("it gives up after about a minute", 80) { playback.problem != null }
        text("The recording couldn't play. Check your internet connection. Then tap Play to try again.").assertIsDisplayed()
        assertFalse(onMain { playback.isPlaying })
    }
}
