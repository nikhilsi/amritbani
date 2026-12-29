package com.omspark.amritbani.speech

import kotlinx.serialization.json.jsonArray
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Family voices: the phone times a recording the way the pipeline timed the catalog's. PaathTiming must give what the
 * Python gives, step by step, on the first 120 lines of Japji Sahib in Khalis recording 1002 with the kirtan model's
 * words, as iOS's PaathTimingTests checks.
 */
class PaathTimingTest {
    private val f = Fixtures.read("paath-timing.json")
    private val romans = f.getValue("romans").texts
    private val familyRomans = f.getValue("familyRomans").texts
    private val duration = f.getValue("duration").number
    private val heardWords = f.list("heard").map { HeardWord(it.jsonArray[0].text, it.jsonArray[1].number, it.jsonArray[2].number) }
    private val heard = f.list("heard").map {
        PaathTiming.Heard(it.jsonArray[3].text.toByteArray(), it.jsonArray[1].number, it.jsonArray[2].number)
    }
    private val passes = f.list("passes").map { it.flag }

    private fun text(key: ByteArray) = String(key)

    /** The same word starts, or both null. */
    private fun same(what: String, want: List<Double>?, got: List<Double>?, within: Double) {
        if (want == null) return assertNull(what, got)
        assertNotNull(what, got)
        assertEquals(what, want.size, got!!.size)
        for ((a, b) in want.zip(got)) assertEquals(what, a, b, within)
    }

    @Test fun keysMatchThePython() {
        val keys = f.list("keys").map { it.texts }
        assertEquals(120, romans.size)
        for ((k, roman) in romans.withIndex()) assertEquals(roman, keys[k], PaathTiming.lineKeys(roman).map(::text))
        for ((word, h) in heardWords.zip(heard)) assertEquals(word.text, text(h.key), SoundKey.key(word.text))
    }

    @Test fun wholeRecordingPlacesMatchThePython() {
        val places = PaathTiming.lineStarts(romans, heard)
        val wanted = f.list("places").map { it.jsonArray }
        assertEquals(wanted.size, places.size)
        for ((k, want) in wanted.withIndex()) {
            val p = places[k]
            assertEquals("line $k start", want[0].number, p.start!!, 1e-9)
            assertEquals("line $k end", want[1].number, p.end!!, 1e-9)
            assertEquals("line $k matched", want[2].int, p.matched)
            assertEquals("line $k words", want[3].int, p.words)
            assertEquals("line $k guessed", want[4].flag, p.guessed)
        }
        val joined = romans.map { r -> PaathTiming.lineKeys(r).fold(ByteArray(0)) { all, key -> all + key } }
        assertEquals(passes, places.indices.map { PaathTiming.passes(joined, it, places[it], heard) })
    }

    @Test fun windowedPlacesMatchThePython() {
        val places = PaathTiming.longLineStarts(romans, heard, f.getValue("window").number, f.getValue("overlap").number)
        val wanted = f.list("windowed").map { it.jsonArray }
        assertEquals(wanted.size, places.size)
        for ((k, want) in wanted.withIndex()) {
            val start = want[0].orNull { it.number }
            if (start == null) {
                assertNull("line $k start", places[k].start)
            } else {
                assertEquals("line $k start", start, places[k].start!!, 1e-9)
                assertEquals("line $k end", want[1].number, places[k].end!!, 1e-9)
            }
            assertEquals("line $k matched", want[2].int, places[k].matched)
        }
    }

    @Test fun wordStartsMatchThePython() {
        val places = PaathTiming.lineStarts(romans, heard)
        for ((k, want) in f.list("wordStarts").withIndex()) {
            val spoken = PaathTiming.spokenRoman(romans[k])
            val got = if (passes[k] && spoken.size >= 2) {
                PaathTiming.wordStarts(spoken, places[k].start!!, places[k].end!!, heard)
            } else {
                null
            }
            same("line $k", want.orNull { it.numbers }, got, 1e-9)
        }
    }

    /**
     * The whole recipe a family recording gets: three tries, the most lines lit, then the pipeline's entries, on the
     * 120 lines with 20 lines in the middle that were never recited; then word starts from each lit row's own times.
     */
    @Test fun familyRowsMatchThePython() {
        val rows = PaathTiming.familyRows(familyRomans, heard, duration)
        val wantedRows = f.list("familyRows").map { it.numbers }
        assertEquals(wantedRows.size, rows.size)
        for ((k, want) in wantedRows.withIndex()) {
            assertEquals("row $k line", want[0].toInt(), rows[k].line)
            assertEquals("row $k start", want[1], rows[k].start, 0.011)
            assertEquals("row $k end", want[2], rows[k].end, 0.011)
            assertEquals("row $k flag", want[3].toInt(), rows[k].flag)
        }
        for ((k, want) in f.list("familyWords").withIndex()) {
            val r = rows[k]
            val spoken = PaathTiming.spokenRoman(familyRomans[r.line])
            val got = if (r.flag == 0 && spoken.size >= 2) PaathTiming.wordStarts(spoken, r.start, r.end, heard) else null
            same("row $k", want.orNull { it.numbers }, got, 0.011)
        }
    }

    /** The same, from sound to rows: the hearing loop with a stand-in for the model that hears the fixture's words. */
    @Test fun theTimerGivesTheSameRowsFromItsWindows() {
        val lines = familyRomans.mapIndexed { k, roman ->
            FamilyVoiceTimer.Line(id = 5000 + k, row = 2 * k, roman = roman, spokenGurmukhi = PaathTiming.spokenRoman(roman).size)
        }
        val shares = mutableListOf<Double>()
        val result = FamilyVoiceTimer.time(CountingSource(duration), lines, FakeModel(heardWords), shares::add)
        assertEquals(duration, result.duration, 0.0)
        val wantedRows = f.list("familyRows").map { it.numbers }
        val wantedWords = f.list("familyWords").map { it.orNull { w -> w.numbers } }
        assertEquals(wantedRows.size, result.rows.size)
        for ((k, row) in result.rows.withIndex()) {
            val line = wantedRows[k][0].toInt()
            assertEquals("row $k", listOf(5000.0 + line, 2.0 * line), listOf(row[0], row[4]))
            assertEquals("row $k start", wantedRows[k][1], row[1], 0.011)
            assertEquals("row $k end", wantedRows[k][2], row[2], 0.011)
            assertEquals("row $k flag", wantedRows[k][3], row[3], 0.0)
            assertEquals("row $k words", wantedWords[k]?.drop(1)?.size ?: 0, row.size - 5)
            for ((a, b) in wantedWords[k].orEmpty().drop(1).zip(row.drop(5))) assertEquals("row $k words", a, b, 0.011)
        }
        assertEquals("the share done only rises", shares.sorted(), shares)
        assertEquals(1.0, shares.last(), 0.0)

        // A line whose Gurmukhi and Roman word counts differ gets no word times.
        val uneven = lines.map { FamilyVoiceTimer.Line(it.id, it.row, it.roman, it.spokenGurmukhi + 1) }
        assertTrue(FamilyVoiceTimer.time(CountingSource(duration), uneven, FakeModel(heardWords)).rows.all { it.size == 5 })
    }

    @Test fun risingRunAndEntries() {
        // The longest strictly rising run wins; ties in time break it.
        assertEquals(listOf(1.0, null, 2.0, 3.0, null, 4.0), PaathTiming.inOrder(listOf(1.0, 5.0, 2.0, 3.0, null, 4.0)))
        assertEquals(listOf(null, null), PaathTiming.inOrder(listOf(null, null)))
        // Dark lines share the time between lit ones by words; lines before the first lit one start at 0:00.
        val e = PaathTiming.entries(listOf(1, 1, 2, 1), listOf(null, 10.0, null, 20.0), duration = 30.0, head = true)
        assertEquals(listOf(0, 1, 2, 3), e.map { it.line })
        assertEquals(listOf(1, 0, 1, 0), e.map { it.flag })
        assertEquals(listOf(0.0, 10.0, 13.33, 20.0), e.map { it.start })
        assertEquals(30.0, e.last().end, 0.0)
        assertTrue(PaathTiming.entries(listOf(1), listOf(null), duration = 5.0, head = true).isEmpty())
    }

    @Test fun halvesRoundAwayFromZero() {
        // 0.125, 0.375 and -0.125 are exact in binary, so these are true halves.
        assertEquals(listOf(0.13, 0.38, -0.13, 0.12, 0.0), listOf(0.125, 0.375, -0.125, 0.1249, 0.0).map(PaathTiming::round2))
    }
}
