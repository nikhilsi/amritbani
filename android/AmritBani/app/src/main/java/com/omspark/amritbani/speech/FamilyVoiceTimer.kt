package com.omspark.amritbani.speech

import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Hears words in up to 30 seconds of 16 kHz mono samples: the kirtan model, or a stand-in in the tests. */
fun interface Hears {
    fun words(samples: FloatArray): List<HeardWord>
}

/**
 * Scores every letter piece in up to 30 seconds of 16 kHz mono samples, 25 times a second: the kirtan model, or a
 * stand-in in the tests.
 */
interface Scores {
    /** The letter pieces. "Nothing here", the blank, is scored after the last of them. */
    val vocab: List<String>

    /** Hands over each frame in turn: its number, and its scores in an array that the next frame writes over. */
    fun eachFrame(samples: FloatArray, body: (Int, FloatArray) -> Unit)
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

    /** A line of a shabad. */
    class ShabadLine(val id: Int, val gurmukhi: String)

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
     * Times a recording of one shabad (#804): its lines in the order sung, repeats included. Rows as above, with the
     * line's place in the shabad for the row.
     */
    fun timeShabad(
        audio: SampleSource, lines: List<ShabadLine>, model: Scores, progress: (Double) -> Unit = {}, checkCancelled: () -> Unit = {},
    ): Result {
        val duration = audio.duration
        val index = KirtanTiming.index(model.vocab)
        val tracker = KirtanTiming.Tracker(
            lines.map { line -> KirtanTiming.spoken(line.gurmukhi).map { KirtanTiming.pieces(it, index) } }, blank = model.vocab.size)
        tracker.expect((duration / KirtanTiming.FRAME).toInt() + 50)
        // Each frame comes from the window it sits deeper in, and a middle window gives exactly 25 seconds of them, so
        // the times never drift.
        val edge = ((WINDOW - HOP) / 2 / KirtanTiming.FRAME).toInt()
        val step = (HOP / KirtanTiming.FRAME).roundToInt()
        eachWindow(audio, checkCancelled) { samples, start ->
            val last = start + WINDOW >= duration
            val from = if (start == 0.0) 0 else edge
            model.eachFrame(samples) { t, scores -> if (t >= from && (last || t < edge + step)) tracker.feed(scores) }
            progress(min(1.0, (start + HOP) / max(duration, 1.0)))
            !last
        }
        checkCancelled()
        val rows = KirtanTiming.rows(tracker, duration).map { r ->
            listOf(lines[r[0].toInt()].id.toDouble(), r[1], r[2], r[3], r[0]) + r.drop(4)
        }
        progress(1.0)
        return Result(rows, duration)
    }

    /**
     * The recording's words with their times: a 30-second window every 25 seconds. A word in an overlap is kept from
     * the window where it sits further from the edge.
     */
    fun hear(
        audio: SampleSource, model: Hears, progress: (Double) -> Unit = {}, checkCancelled: () -> Unit = {},
    ): List<HeardWord> {
        val duration = audio.duration
        val edge = (WINDOW - HOP) / 2
        val words = mutableListOf<HeardWord>()
        eachWindow(audio, checkCancelled) { samples, start ->
            val got = model.words(samples)
            val from = if (start == 0.0) 0.0 else edge
            // The last window keeps to its end: it's the last when no window starts after it.
            val to = if (start + HOP < duration) WINDOW - edge else WINDOW
            for (w in got) {
                if (from <= w.start && w.start < to) words += HeardWord(w.text, start + w.start, start + w.end)
            }
            progress(min(1.0, (start + HOP) / max(duration, 1.0)))
            true
        }
        return words
    }

    /**
     * Hands over a 30-second window every 25 seconds, with where it starts, until the recording ends or `body` says it
     * needs no more.
     */
    private fun eachWindow(audio: SampleSource, checkCancelled: () -> Unit, body: (samples: FloatArray, start: Double) -> Boolean) {
        val duration = audio.duration
        val windowSamples = (WINDOW * SAMPLE_RATE).toInt()
        val hopSamples = (HOP * SAMPLE_RATE).toInt()
        var buffer = FloatArray(windowSamples)
        var count = 0                                       // the samples waiting in the buffer
        var start = 0.0
        var wanted = true

        fun look() {
            if (count == 0) {                               // the file ran a little short of its length
                start = duration
                return
            }
            checkCancelled()
            wanted = body(buffer.copyOf(min(windowSamples, count)), start)
            val heard = min(hopSamples, count)
            buffer.copyInto(buffer, 0, heard, count)
            count -= heard
            start += HOP
        }

        while (wanted) {
            val samples = audio.read() ?: break
            if (count + samples.size > buffer.size) buffer = buffer.copyOf(count + samples.size)
            samples.copyInto(buffer, count)
            count += samples.size
            while (wanted && count >= windowSamples) look()
        }
        while (wanted && start < duration) look()           // the last, shorter windows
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
