package com.omspark.amritbani.logic

import com.omspark.amritbani.data.Line
import com.omspark.amritbani.logic.HukamnamaLogic.Note
import java.time.Instant
import java.time.LocalDate
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * When the app asks for the Hukamnama, and what it says about an older one. The day is Amritsar's, 5.5 hours ahead of
 * UTC. iOS's HukamnamaLogicTests, then BaniDB's answer and Home's line, which iOS doesn't test.
 */
class HukamnamaLogicTest {
    private fun ask(now: String, lastTry: String?, failed: Boolean = false, has: Boolean = true, todays: Boolean = false) =
        HukamnamaLogic.shouldAsk(Instant.parse(now), lastTry?.let(Instant::parse), failed, has, todays)

    @Test fun todaysIsntAskedForAgain() {
        assertFalse(ask("2026-12-28T10:00:00Z", lastTry = null, todays = true))
    }

    @Test fun asksAtOnceTheFirstTimeAndWithNothingToShow() {
        assertTrue(ask("2026-12-28T10:00:00Z", lastTry = null))
        assertTrue(ask("2026-12-28T10:00:05Z", lastTry = "2026-12-28T10:00:00Z", has = false))
    }

    @Test fun waitsHalfAnHourWhenTodaysIsntOut() {
        assertFalse(ask("2026-12-28T00:20:00Z", lastTry = "2026-12-28T00:00:00Z"))
        assertTrue(ask("2026-12-28T00:31:00Z", lastTry = "2026-12-28T00:00:00Z"))
    }

    /** Midnight in Amritsar is 18:30 UTC: ten minutes after a try, but a new day. */
    @Test fun aNewDayInAmritsarAsksAtOnce() {
        assertTrue(ask("2026-12-28T18:35:00Z", lastTry = "2026-12-28T18:25:00Z"))
    }

    @Test fun aFailedTryWaitsAMinuteNotHalfAnHour() {
        assertFalse(ask("2026-12-28T10:00:30Z", lastTry = "2026-12-28T10:00:00Z", failed = true))
        assertTrue(ask("2026-12-28T10:01:30Z", lastTry = "2026-12-28T10:00:00Z", failed = true))
    }

    /** "Hasn't been posted" only once BaniDB has said so today. */
    @Test fun theNote() {
        val now = Instant.parse("2026-12-28T18:35:00Z")          // December 29 in Amritsar
        val yesterday = Instant.parse("2026-12-28T18:25:00Z")
        val today = Instant.parse("2026-12-28T18:32:00Z")
        assertNull(HukamnamaLogic.note(isTodays = true, lastFailed = true, lastAnswer = null, now))
        assertNull(HukamnamaLogic.note(isTodays = false, lastFailed = false, lastAnswer = null, now))
        assertNull(HukamnamaLogic.note(isTodays = false, lastFailed = false, lastAnswer = yesterday, now))
        assertEquals(Note.NOT_POSTED_YET, HukamnamaLogic.note(isTodays = false, lastFailed = false, lastAnswer = today, now))
        assertEquals(Note.OFFLINE, HukamnamaLogic.note(isTodays = false, lastFailed = true, lastAnswer = today, now))
    }

    // BaniDB's answer

    @Test fun readsTheDateAndEveryVerse() {
        val h = HukamnamaLogic.parse("""
            {"isLatest":false,"date":{"gregorian":{"month":12,"date":6,"year":2026},"nanakshahi":{"english":{"month":"Maghar"}}},
             "shabadIds":[2,3],"shabads":[
              {"shabadInfo":{"shabadId":2},"verses":[{"verseId":30905,"verse":{"unicode":"x"}},{"verseId":30906}]},
              {"verses":[{"verseId":30907}]}]}
            """)
        assertEquals(Hukamnama(2026, 12, 6, listOf(30905, 30906, 30907), isLatest = false), h)
        assertTrue(h!!.isFor(LocalDate.of(2026, 12, 6)))
        assertFalse(h.isFor(LocalDate.of(2026, 12, 7)))
    }

    @Test fun anAnswerWithoutIsLatestIsTheLatest() {
        val answer = """"date":{"gregorian":{"month":12,"date":6,"year":2026}},"shabads":[{"verses":[{"verseId":1}]}]}"""
        assertTrue(HukamnamaLogic.parse("{$answer")!!.isLatest)
        assertTrue(HukamnamaLogic.parse("""{"isLatest":null,$answer""")!!.isLatest)
    }

    @Test fun anythingElseIsAFailure() {
        assertNull("no verses", HukamnamaLogic.parse("""{"date":{"gregorian":{"month":12,"date":6,"year":2026}},"shabads":[{"verses":[]}]}"""))
        assertNull("no date", HukamnamaLogic.parse("""{"shabads":[{"verses":[{"verseId":1}]}]}"""))
        assertNull("a web page", HukamnamaLogic.parse("<html></html>"))
        assertNull("nothing", HukamnamaLogic.parse(""))
    }

    @Test fun isSavedAsTheIPhoneSavesIt() {
        assertEquals("""{"year":2026,"month":12,"day":6,"lineIds":[1,2],"isLatest":true}""",
            Json.encodeToString(Hukamnama(2026, 12, 6, listOf(1, 2), true)))
    }

    // Home's row

    @Test fun headingsAreToldByTheirWords() {
        assertTrue("names the Guru", HukamnamaLogic.isHeading("ਸੋਰਠਿ ਮਹਲਾ ੫ ਘਰੁ ੧ ਤਿਤੁਕੇ"))
        assertTrue("three words", HukamnamaLogic.isHeading("ੴ ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ ॥"))
        assertTrue("a raag", HukamnamaLogic.isHeading("ਰਾਗੁ ਸੂਹੀ ਛੰਤ ਬਾਣੀ ਭਗਤ ॥"))
        assertTrue("a salok", HukamnamaLogic.isHeading("ਸਲੋਕ ਭਗਤ ਕਬੀਰ ਜੀਉ ਕੇ ॥"))
        assertFalse(HukamnamaLogic.isHeading("ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ ਜੇ ਸੋਚੀ ਲਖ ਵਾਰ ॥"))
    }

    /** Swift compares whole letters with their vowel signs, so ਸਲੋਕੁ doesn't start with ਸਲੋਕ. */
    @Test fun aLongerVowelSignIsAnotherWord() {
        assertFalse(HukamnamaLogic.isHeading("ਸਲੋਕੁ ਭਗਤ ਕਬੀਰ ਜੀਉ ਕੇ ॥"))
        assertTrue("letters may follow", HukamnamaLogic.isHeading("ਸਲੋਕਨ ਭਗਤ ਕਬੀਰ ਜੀਉ ਕੇ ॥"))
    }

    @Test fun homeShowsTheFirstLineThatIsntAHeading() {
        val texts = listOf("ਸੋਰਠਿ ਮਹਲਾ ੫ ਘਰੁ ੧ ਤਿਤੁਕੇ", "ੴ ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ ॥", "ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ ਜੇ ਸੋਚੀ ਲਖ ਵਾਰ ॥", "ਚੁਪੈ ਚੁਪ ਨ ਹੋਵਈ ਜੇ ਲਾਇ ਰਹਾ ਲਿਵ ਤਾਰ ॥")
        fun line(id: Int) = texts.getOrNull(id)?.let { Line(id, it, "", "") }
        assertEquals(2, HukamnamaLogic.firstLine(listOf(0, 1, 2, 3), ::line)?.id)
        assertEquals("all headings: the first line", 0, HukamnamaLogic.firstLine(listOf(0, 1), ::line)?.id)
        assertEquals("only the first six are looked at", 1, HukamnamaLogic.firstLine(listOf(1, 1, 1, 1, 1, 1, 2), ::line)?.id)
        assertNull(HukamnamaLogic.firstLine(listOf(9), ::line))
    }
}
