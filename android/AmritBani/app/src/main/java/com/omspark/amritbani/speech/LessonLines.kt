package com.omspark.amritbani.speech

import com.omspark.amritbani.data.Line
import com.omspark.amritbani.data.TimingEntry

/** A line a lesson teaches, and where the voice recites it, in seconds. */
data class LessonLine(
    /** The line's place in the bani's full list of lines (all lengths). */
    val row: Int,
    val line: Line,
    val start: Double,
    val end: Double,
    /** The spoken Roman words, which get the marks. */
    val words: List<String>,
    /** The spoken Gurmukhi words when there are as many, to name a word in a tip. */
    val gurmukhiWords: List<String>?,
) {
    /** The word to name in a tip: Gurmukhi when the counts match, else Roman. */
    fun name(word: Int): String = (gurmukhiWords ?: words)[word]
}

/** Which of a bani's lines a lesson can teach, ported from makeLessonLines in iOS's BaniReaderView.swift. */
object LessonLines {
    /** The model hears 30 seconds at a time, so a longer line than this can't be marked. */
    const val LONGEST = 28.0

    /** A line on the reader's screen: its row in the bani, if it has one, and its spoken Gurmukhi words. */
    class Shown(val row: Int?, val line: Line, val spokenGurmukhi: List<String>)

    /**
     * The lines a lesson can teach in the chosen voice: shown at this length, lit in its timing, and with words.
     * `timing` is the recording's; give an empty one for a recording that isn't timed.
     */
    fun make(shown: List<Shown>, timing: List<TimingEntry>): List<LessonLine> {
        val lit = mutableMapOf<Int, TimingEntry>()
        for (e in timing) if (e.passed && e.row !in lit) lit[e.row] = e
        return shown.mapNotNull { item ->
            val row = item.row ?: return@mapNotNull null
            val e = lit[row] ?: return@mapNotNull null
            val words = PaathTiming.spokenRoman(item.line.r)
            if (e.end - e.start > LONGEST || words.isEmpty()) return@mapNotNull null
            LessonLine(row, item.line, e.start, e.end, words, item.spokenGurmukhi.takeIf { it.size == words.size })
        }
    }
}
