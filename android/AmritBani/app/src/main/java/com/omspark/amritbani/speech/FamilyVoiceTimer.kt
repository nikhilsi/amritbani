package com.omspark.amritbani.speech

import kotlin.math.max
import kotlin.math.min

/** Hears words in up to 30 seconds of 16 kHz mono samples: the kirtan model, or a stand-in in the tests. */
fun interface Hears {
    fun words(samples: FloatArray): List<HeardWord>
}

/** A recording as 16 kHz mono samples (both channels mixed), read a piece at a time. */
interface SampleSource {
    /** The recording's length in seconds. */
    val duration: Double

    /** The next samples, as many as is handy, or null at the end. */
    fun read(): FloatArray?
}

/**
 * Family voices: works out when each line of a bani starts in a family member's recording, on the phone, ported from
 * iOS's FamilyVoiceTimer.swift (docs/family-voice-spec.md F1). The kirtan model hears the recording in 30-second
 * windows that overlap by 5 seconds, and PaathTiming places the lines and words the way the pipeline did. It takes a
 * while, so call it off the main thread.
 */
object FamilyVoiceTimer {
    /**
     * One row of the bani (all lengths), as the reader numbers them. `spokenGurmukhi` is how many spoken Gurmukhi words
     * the reader counts in it (ReaderLogic.spokenWordIndices): word times are kept only when the counts match.
     */
    class Line(val id: Int, val row: Int, val roman: String, val spokenGurmukhi: Int)

    /** Timing rows in the bundled files' form: [line ID, start, end, flag, row, word 2 start, ...]. */
    class Result(val rows: List<List<Double>>, val duration: Double)

    const val SAMPLE_RATE = 16_000
    const val WINDOW = 30.0
    const val HOP = 25.0

    /**
     * Times a recording against `lines`. `progress` gets the share done, 0 to 1. `checkCancelled` is called before each
     * window and between the steps after: it throws when the work should stop (the sheet closed).
     */
    fun time(
        audio: SampleSource, lines: List<Line>, model: Hears, progress: (Double) -> Unit = {}, checkCancelled: () -> Unit = {},
    ): Result {
        val words = hear(audio, model, { progress(0.9 * it) }, checkCancelled)
        checkCancelled()
        val rows = rows(lines, words, audio.duration, checkCancelled)
        progress(1.0)
        return Result(rows, audio.duration)
    }

    /**
     * The recording's words with their times: a 30-second window every 25 seconds. A word in an overlap is kept from
     * the window where it sits further from the edge.
     */
    fun hear(
        audio: SampleSource, model: Hears, progress: (Double) -> Unit = {}, checkCancelled: () -> Unit = {},
    ): List<HeardWord> {
        val duration = audio.duration
        val windowSamples = (WINDOW * SAMPLE_RATE).toInt()
        val hopSamples = (HOP * SAMPLE_RATE).toInt()
        val edge = (WINDOW - HOP) / 2
        var buffer = FloatArray(windowSamples)
        var count = 0                                       // the samples waiting in the buffer
        var start = 0.0
        val words = mutableListOf<HeardWord>()

        fun look() {
            if (count == 0) {                               // the file ran a little short of its length
                start = duration
                return
            }
            checkCancelled()
            val got = model.words(buffer.copyOf(min(windowSamples, count)))
            val from = if (start == 0.0) 0.0 else edge
            // The last window keeps to its end: it's the last when no window starts after it.
            val to = if (start + HOP < duration) WINDOW - edge else WINDOW
            for (w in got) {
                if (from <= w.start && w.start < to) words += HeardWord(w.text, start + w.start, start + w.end)
            }
            val heard = min(hopSamples, count)
            buffer.copyInto(buffer, 0, heard, count)
            count -= heard
            start += HOP
            progress(min(1.0, start / max(duration, 1.0)))
        }

        while (true) {
            val samples = audio.read() ?: break
            if (count + samples.size > buffer.size) buffer = buffer.copyOf(count + samples.size)
            samples.copyInto(buffer, count)
            count += samples.size
            while (count >= windowSamples) look()
        }
        while (start < duration) look()                     // the last, shorter windows
        return words
    }

    /** The timing rows for the words heard. */
    fun rows(lines: List<Line>, words: List<HeardWord>, duration: Double, checkCancelled: () -> Unit = {}): List<List<Double>> {
        val heard = words.map { PaathTiming.Heard(SoundKey.key(it.text).toByteArray(), it.start, it.end) }
            .filter { it.key.isNotEmpty() }
            .sortedBy { it.start }                          // words with the same start keep their order
        val entries = PaathTiming.familyRows(lines.map { it.roman }, heard, duration)
        checkCancelled()
        return entries.map { e ->
            val line = lines[e.line]
            val row = listOf(line.id.toDouble(), e.start, e.end, e.flag.toDouble(), line.row.toDouble())
            // Word starts on a lit line whose spoken words the reader counts the same, from the row's own times.
            val spoken = PaathTiming.spokenRoman(line.roman)
            val starts = if (e.flag == 0 && spoken.size >= 2 && spoken.size == line.spokenGurmukhi) {
                PaathTiming.wordStarts(spoken, e.start, e.end, heard)
            } else {
                null
            }
            row + starts.orEmpty().drop(1).map(PaathTiming::round2)
        }
    }
}
