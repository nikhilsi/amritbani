package com.omspark.amritbani.logic

import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.data.TimingEntry
import com.omspark.amritbani.data.TrackTiming
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private fun track(id: Int, bani: Int, voice: Int, vararg lengths: String): AudioTrack = fromJson(
    """{"track":$id,"bani":$bani,"voice":"V$voice","voice_id":$voice,"lengths":[${lengths.joinToString(",") { "\"$it\"" }}],
        "file":"daily/$id.m4a","duration":100,"bytes":1,"source":"Khalis Foundation","pass_rate":1.0}"""
)

/** iOS's PlaybackLogicTests. */
class PlaybackLogicTest {
    // Rows are places in the bani's full list of lines. Line 2 sits at rows 1 and 4 in the text, as
    // ੴ ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ does twice in Anand Sahib.
    private val entries = listOf(
        TimingEntry(lineId = 1, start = 8.0, end = 17.7, passed = true, row = 0),
        TimingEntry(lineId = 2, start = 17.7, end = 18.6, passed = true, row = 1),
        TimingEntry(lineId = 3, start = 18.6, end = 21.3, passed = false, row = 2),
        TimingEntry(lineId = 4, start = 21.3, end = 25.0, passed = true, row = 3),
        TimingEntry(lineId = 2, start = 25.0, end = 26.0, passed = true, row = 4),
    )

    @Test fun theRowLitIsTheLastToStart() {
        assertNull("nothing before the first line", PlaybackLogic.litRow(3.0, entries))
        assertEquals(0, PlaybackLogic.litRow(8.0, entries))
        assertEquals(1, PlaybackLogic.litRow(18.0, entries))
        assertEquals(3, PlaybackLogic.litRow(24.9, entries))
        assertEquals("the second copy of line 2, not the first", 4, PlaybackLogic.litRow(99.0, entries))
    }

    @Test fun aFailedLineIsNotLit() {
        assertNull(PlaybackLogic.litRow(19.0, entries))
        assertEquals(2, PlaybackLogic.entryIndex(19.0, entries))
    }

    @Test fun aRowStartsAtItsOwnTimeOrTheNextTimedRow() {
        assertEquals(17.7, PlaybackLogic.startTime(1, entries))
        assertEquals("the second copy has its own time", 25.0, PlaybackLogic.startTime(4, entries))
        assertEquals("a failed row starts at the next timed one", 21.3, PlaybackLogic.startTime(2, entries))
        assertNull(PlaybackLogic.startTime(9, entries))
    }

    @Test fun theChosenVoiceWinsWhenItHasTheLength() {
        val tracks = listOf(track(1021, 21, 4, "taksal"), track(4021, 21, 10, "sgpc"))
        val pick = PlaybackLogic.track(21, "taksal", preferredVoice = 4, tracks)!!
        assertEquals(1021, pick.track.track)
        assertFalse(pick.fellBack)
    }

    @Test fun withNoChoiceTheDefaultVoicePlays() {
        val tracks = listOf(track(1002, 2, 4, "sgpc"), track(4002, 2, 10, "sgpc"))
        assertEquals(4002, PlaybackLogic.track(2, "sgpc", null, tracks)?.track?.track)
    }

    @Test fun aVoiceWithoutTheLengthFallsBackAndSaysSo() {
        val tracks = listOf(track(1021, 21, 4, "taksal"), track(4021, 21, 10, "sgpc"))
        val pick = PlaybackLogic.track(21, "taksal", preferredVoice = 10, tracks)!!
        assertEquals(1021, pick.track.track)
        assertTrue(pick.fellBack)
        assertNull("no recording at this length", PlaybackLogic.track(21, "buddhaDal", 10, tracks))
    }

    @Test fun withNoChoiceTheFallbackIsStillNamed() {
        // Spec 3.6's own case: a fresh install at Taksal length plays Rehras by Bhai Jarnail Singh, and says so.
        val tracks = listOf(track(1021, 21, 4, "taksal"), track(4021, 21, 10, "sgpc"))
        val pick = PlaybackLogic.track(21, "taksal", null, tracks)!!
        assertEquals(1021, pick.track.track)
        assertTrue(pick.fellBack)
        // A bani the default voice never recites has nothing to fall back from.
        assertFalse(PlaybackLogic.track(9, "taksal", null, listOf(track(1009, 9, 4, "taksal")))!!.fellBack)
    }

    @Test fun theSameRecordingResumesByTime() {
        assertEquals(42.5, PlaybackLogic.resumeTime(Place(7, 42.5, lineId = 4, row = 3), 7, entries), 0.0)
    }

    @Test fun anotherRecordingResumesByRowOrTheNextRowItTimes() {
        assertEquals(21.3, PlaybackLogic.resumeTime(Place(7, 42.5, lineId = 4, row = 3), 8, entries), 0.0)
        // The saved row isn't recited at the new length (or failed): the next row the new recording times.
        assertEquals(21.3, PlaybackLogic.resumeTime(Place(7, 5.0, lineId = 3, row = 2), 8, entries), 0.0)
        assertEquals(0.0, PlaybackLogic.resumeTime(Place(7, 5.0), 8, entries), 0.0)
    }

    /** A place is saved under the iPhone's names, without the ones it doesn't have. */
    @Test fun aPlaceIsSavedAsTheIPhoneSavesIt() {
        assertEquals("""{"track":7,"seconds":42.5,"lineId":4,"row":3}""", Json.encodeToString(Place(7, 42.5, 4, 3)))
        assertEquals("""{"track":7,"seconds":5.0}""", Json.encodeToString(Place(7, 5.0)))
        assertEquals(Place(7, 5.0), fromJson<Place>("""{"track":7,"seconds":5}"""))
        assertEquals(SetPlace(1, 4, Place(7, 5.0, 4, 3)), fromJson<SetPlace>("""{"index":1,"baniId":4,"place":{"track":7,"seconds":5,"lineId":4,"row":3}}"""))
    }
}

/** iOS's StepAndSetTests. */
class StepAndSetTest {
    private val entries = listOf(
        TimingEntry(lineId = 1, start = 8.0, end = 17.7, passed = true, row = 0),
        TimingEntry(lineId = 2, start = 17.7, end = 18.6, passed = true, row = 1),
        TimingEntry(lineId = 3, start = 18.6, end = 21.3, passed = false, row = 2),
        TimingEntry(lineId = 4, start = 21.3, end = 25.0, passed = true, row = 3),
    )

    @Test fun nextGoesToTheNextLitLine() {
        assertEquals("before the first line, Next is the first", 8.0, PlaybackLogic.nextLineStart(3.0, entries))
        assertEquals("a failed line is skipped", 21.3, PlaybackLogic.nextLineStart(17.8, entries))
        assertNull("the last line: a set steps to its next bani", PlaybackLogic.nextLineStart(22.0, entries))
    }

    @Test fun previousRestartsTheLineOrGoesBackOne() {
        assertEquals("well into a line: back to its start", 8.0, PlaybackLogic.previousLineStart(13.0, entries))
        assertEquals("just after a start: the lit line before", 17.7, PlaybackLogic.previousLineStart(22.0, entries))
        assertNull("the first line: a set steps back a bani", PlaybackLogic.previousLineStart(8.5, entries))
        assertNull(PlaybackLogic.previousLineStart(3.0, entries))
    }

    @Test fun aSetPlaysEachBaniInOrderWithItsVoice() {
        val tracks = listOf(track(4002, 2, 10, "sgpc"), track(1002, 2, 4, "sgpc"), track(4004, 4, 10, "sgpc"), track(4009, 9, 10, "sgpc"))
        val list = PlaybackLogic.playlist(listOf(2, 4, 9, 36), "sgpc", mapOf(2 to 4), tracks)
        assertEquals("Japji in the chosen voice; Dukh Bhanjani has no recording", listOf(1002, 4004, 4009), list.map { it.track })
        assertEquals(listOf(4, 10), PlaybackLogic.voices(2, "sgpc", tracks).map { it.voiceId })
    }

    @Test fun aSetContinuesAtItsSavedBani() {
        assertEquals(PlaybackLogic.ContinueAt(1, fromPlace = true), PlaybackLogic.continueIndex(4, listOf(2, 4, 6), listOf(2, 4, 6)))
    }

    @Test fun aSavedBaniWithNoRecordingAtThisLengthContinuesAtTheNextOne() {
        // Chaupai (9) has no recording at this length: Continue starts the bani after it, from its top.
        assertEquals(PlaybackLogic.ContinueAt(1, fromPlace = false), PlaybackLogic.continueIndex(9, listOf(2, 9, 10), listOf(2, 10)))
        assertNull("nothing after it", PlaybackLogic.continueIndex(10, listOf(2, 9, 10), listOf(2, 9)))
    }

    // The word being recited

    @Test fun theWordLitIsTheLastToStart() {
        val e = TimingEntry(1, 10.0, 14.0, passed = true, row = 0, wordStarts = listOf(10.0, 10.8, 11.5, 13.0))
        assertEquals("the first word lights with the line", 0, PlaybackLogic.wordIndex(10.0, e))
        assertEquals(0, PlaybackLogic.wordIndex(10.79, e))
        assertEquals(1, PlaybackLogic.wordIndex(10.8, e))
        assertEquals(2, PlaybackLogic.wordIndex(12.9, e))
        assertEquals("the last word stays lit to the line's end", 3, PlaybackLogic.wordIndex(13.9, e))
        assertEquals("before the line, the caller has no entry; the first word is the floor", 0, PlaybackLogic.wordIndex(9.0, e))
    }

    @Test fun noWordWithoutWordTimesOrOnADarkLine() {
        assertNull("a row with no word times lights as a whole line", PlaybackLogic.wordIndex(9.0, entries[0]))
        val dark = TimingEntry(3, 18.6, 21.3, passed = false, row = 2, wordStarts = listOf(18.6, 19.5))
        assertNull(PlaybackLogic.wordIndex(19.6, dark))
    }

    @Test fun rowsDecodeWithAndWithoutWordTimes() {
        val entries = fromJson<TrackTiming>("""{"track":1,"lines":[[1,2.0,5.0,0,0,2.6,3.1],[2,5.0,7.0,0,1],[3,7.0,9.0,1,2]]}""").entries
        assertEquals(listOf(listOf(2.0, 2.6, 3.1), emptyList(), emptyList()), entries.map { it.wordStarts })
        assertEquals("the first five values read as before", listOf(0, 1, 2), entries.map { it.row })
    }

    /** "Continue from" at a shorter length: the saved line if it shows, else the next one that does. */
    @Test fun continueRow() {
        assertEquals(12, PlaybackLogic.continueRow(12, listOf(1, 12, 40)))
        assertEquals(40, PlaybackLogic.continueRow(13, listOf(1, 12, 40)))
        assertNull(PlaybackLogic.continueRow(41, listOf(1, 12, 40)))
    }
}
