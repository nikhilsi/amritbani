package com.omspark.amritbani.speech

import com.omspark.amritbani.data.Line
import com.omspark.amritbani.data.TimingEntry
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Which lines a lesson can teach (makeLessonLines in iOS's BaniReaderView.swift, which has no test of its own). */
class LessonLinesTest {
    private fun shown(row: Int?, roman: String = "sat naam ||1||", gurmukhi: List<String> = listOf("ਸਤਿ", "ਨਾਮੁ")) =
        LessonLines.Shown(row, Line(id = 100 + (row ?: 0), g = "ਸਤਿ ਨਾਮੁ ॥੧॥", r = roman, h = ""), gurmukhi)

    private fun timed(row: Int, start: Double, end: Double, passed: Boolean = true) =
        TimingEntry(lineId = 100 + row, start = start, end = end, passed = passed, row = row)

    @Test fun onlyShownLitLinesWithWordsAndNotTooLong() {
        val shown = listOf(
            shown(0), shown(1), shown(2), shown(null), shown(3, roman = "||2||"), shown(4), shown(5), shown(6),
        )
        val timing = listOf(
            timed(0, 0.0, 4.0), timed(1, 4.0, 8.0, passed = false), timed(3, 8.0, 9.0), timed(4, 10.0, 38.0),
            timed(5, 40.0, 68.5), timed(6, 70.0, 72.0, passed = false), timed(6, 72.0, 75.0), timed(6, 80.0, 82.0),
            timed(7, 90.0, 92.0),
        )
        val lines = LessonLines.make(shown, timing)
        // Row 1 is dark, 2 has no time, 3 has no words, 5 is over 28 seconds, 7 isn't shown; 4 is exactly 28.
        assertEquals(listOf(0, 4, 6), lines.map { it.row })
        assertEquals("the first lit time of a row", 72.0 to 75.0, lines[2].start to lines[2].end)
        assertEquals(listOf("sat", "naam"), lines[0].words)
        assertEquals("a recording with no timings", emptyList<LessonLine>(), LessonLines.make(shown, emptyList()))
    }

    @Test fun aWordIsNamedInGurmukhiWhenTheCountsMatch() {
        val timing = listOf(timed(0, 0.0, 4.0))
        assertEquals("ਨਾਮੁ", LessonLines.make(listOf(shown(0)), timing).single().name(1))
        val uneven = LessonLines.make(listOf(shown(0, gurmukhi = listOf("ਸਤਿਨਾਮੁ"))), timing).single()
        assertNull(uneven.gurmukhiWords)
        assertEquals("naam", uneven.name(1))
    }
}
