package com.omspark.amritbani.speech

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Base64
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Recordings of a shabad (#804): the app's timing gives the same rows as scripts/kirtan_timing.py, on a kirtan with
 * talk, repeats and a long gap (fixture from scripts/trials/2026-12-31-kirtan-lines/fixture.py), as iOS's
 * KirtanTimingTests checks.
 */
class KirtanTimingTest {
    private val f = Fixtures.read("kirtan-timing.json")
    private val vocab = f.getValue("vocab").texts
    private val lines = f.getValue("lines").texts
    private val duration = f.getValue("duration").number
    private val frames = f.getValue("frames").int
    private val rows = f.list("rows").map { it.numbers }
    private val index = KirtanTiming.index(vocab)
    private val blank = vocab.size

    /** The model's scores, rebuilt frame by frame: the shabad's own pieces, the best piece, and very low for the rest. */
    private val scores: List<FloatArray> = run {
        val used = f.list("used").map { it.int }
        val top = f.list("top").map { it.int }
        val topScore = f.list("topScore").map { it.int }
        val values = ByteBuffer.wrap(Base64.getDecoder().decode(f.getValue("scores").text)).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
        assertEquals(frames * used.size, values.remaining())
        List(frames) { t ->
            FloatArray(blank + 1) { -125f }.also { e ->
                for ((i, p) in used.withIndex()) e[p] = values[t * used.size + i] / 256f
                e[top[t]] = topScore[t] / 256f
            }
        }
    }

    private fun linePieces() = lines.map { line -> KirtanTiming.spoken(line).map { KirtanTiming.pieces(it, index) } }

    @Test fun rowsMatchThePython() {
        val tracker = KirtanTiming.Tracker(linePieces(), blank)
        scores.forEach(tracker::feed)
        assertEquals(rows, KirtanTiming.rows(tracker, duration))
    }

    @Test fun wordsAreCutAsThePythonCutsThem() {
        for (w in f.list("words").map { it.jsonObject }) {
            val line = w.getValue("g").text
            val want = w.list("pieces").map { word -> word.jsonArray.map { it.int } }
            assertEquals(line, want, KirtanTiming.spoken(line).map { KirtanTiming.pieces(it, index) })
        }
    }

    /** The rows play as any recording's do: in time order, a word time for every spoken word, never going back. */
    @Test fun rowsPlay() {
        var last = 0.0
        for (r in rows) {
            assertTrue(r[1] >= last)
            assertTrue(r[2] > r[1])
            last = r[1]
            if (r[3] != 0.0) continue
            val words = listOf(r[1]) + r.drop(4)
            assertEquals(KirtanTiming.spoken(lines[r[0].toInt()]).size, words.size)
            assertEquals(words.sorted(), words)
        }
        // The talk at the start is dark, and so is the talk in the middle.
        assertTrue(rows[0][1] > 20)
        assertTrue(rows.any { it[3] == 1.0 && it[2] - it[1] > 20 })
    }

    /** A made-up shabad of two one-word lines: sung, repeated, gone back to, and nothing in a silence. */
    @Test fun repeatsAndSilence() {
        val quiet = 3
        fun frame(p: Int) = FloatArray(4) { if (it == p) -0.01f else -9f }
        val one = KirtanTiming.Tracker(listOf(listOf(listOf(0), listOf(1)), listOf(listOf(2))), quiet)
        for (p in listOf(0, 1, 0, 1, 2)) {
            repeat(15) { one.feed(frame(p)) }
            repeat(15) { one.feed(frame(quiet)) }
        }
        // Line 1, line 1 again as its own row. Line 2 is one piece long, half a second: too short to light.
        assertEquals(listOf(0.0, 0.0), KirtanTiming.rows(one, 6.0).map { it[0] })
        val silent = KirtanTiming.Tracker(listOf(listOf(listOf(0))), quiet)
        repeat(200) { silent.feed(frame(quiet)) }
        assertEquals(emptyList<Any>(), KirtanTiming.rows(silent, 8.0))
        val nothing = KirtanTiming.Tracker(emptyList(), quiet)
        nothing.expect(200)
        nothing.feed(frame(quiet))
        assertEquals(emptyList<Any>(), KirtanTiming.rows(nothing, 8.0))
    }

    /**
     * A line lights when enough of its pieces were clearly heard: two of a short line's five, seven of a long one's
     * twenty. The rest were sung too, but the model liked another letter a little better.
     */
    @Test fun aLineNotClearlyHeardStaysDark() {
        fun litLines(pieces: Int, clear: Int): Int {
            val other = pieces                              // a letter that isn't in the line
            val tracker = KirtanTiming.Tracker(listOf(listOf((0 until pieces).toList())), blank = pieces + 1)
            for (p in 0 until pieces) {
                val frame = FloatArray(pieces + 2) { -9f }
                frame[other] = if (p < clear) -9f else -0.1f
                frame[p] = if (p < clear) -0.1f else -0.85f
                repeat(10) { tracker.feed(frame) }
            }
            return KirtanTiming.rows(tracker, pieces * 0.4).size
        }
        assertEquals(listOf(0, 1), listOf(1, 2).map { litLines(pieces = 5, clear = it) })
        assertEquals(listOf(0, 1), listOf(6, 7).map { litLines(pieces = 20, clear = it) })
    }

    /** One letter held long isn't the same letter twice: the second needs a gap before it. */
    @Test fun aHeldLetterIsNotTwo() {
        val quiet = 2
        fun wordStarts(vararg sung: Pair<Int, Int>): List<Double> {
            val tracker = KirtanTiming.Tracker(listOf(listOf(listOf(0), listOf(0), listOf(1))), quiet)
            for ((p, frames) in sung) repeat(frames) { tracker.feed(FloatArray(3) { if (it == p) -0.01f else -9f }) }
            return KirtanTiming.rows(tracker, 3.0).single().drop(4)
        }
        assertEquals(listOf(0.8, 1.4), wordStarts(0 to 15, quiet to 5, 0 to 15, 1 to 15))
        // Only one of the first two words was sung. The path takes it for the second, and both get its time.
        assertEquals(listOf(0.0, 1.2), wordStarts(0 to 30, 1 to 30))
    }

    /** One frame more than the path's memory holds: the recording plays without its lines lit. */
    @Test fun aRecordingPastTheMemoryLightsNothing() {
        val bytesPerFrame = (linePieces().flatten().flatten().size + 1) / 2
        val fits = KirtanTiming.Tracker(linePieces(), blank, maxBytes = frames * bytesPerFrame)
        scores.forEach(fits::feed)
        assertEquals(rows, KirtanTiming.rows(fits, duration))
        fits.feed(scores.last())
        assertTrue(fits.tooLong)
        assertEquals(emptyList<Any>(), KirtanTiming.rows(fits, duration))
    }

    private fun standIn(all: Int, starts: MutableList<Double>) = object : Scores {
        override val vocab = this@KirtanTimingTest.vocab
        override fun eachFrame(samples: FloatArray, body: (Int, FloatArray) -> Unit) {
            val first = samples[0].toInt() / 640                // 640 samples a frame
            val here = samples.size / 640
            starts += samples[0] / 16_000.0
            for (t in 0 until here) {
                val deaf = (t < 50 && first > 0) || (t >= here - 50 && first + here < all)
                body(t, if (deaf) FloatArray(blank + 1) { if (it == blank) 0f else -125f } else scores[first + t])
            }
        }
    }

    /** A last window that's nearly full is heard to its end. */
    @Test fun theLastSecondsAreHeard() {
        val n = 1995                                            // 79.8 seconds: the last window starts at 50
        val whole = KirtanTiming.Tracker(linePieces(), blank)
        scores.take(n).forEach(whole::feed)
        val starts = mutableListOf<Double>()
        val shabad = lines.mapIndexed { k, line -> FamilyVoiceTimer.ShabadLine(id = k, gurmukhi = line) }
        val result = FamilyVoiceTimer.timeShabad(CountingSource(n * KirtanTiming.FRAME), shabad, standIn(n, starts))
        assertEquals(listOf(0.0, 25.0, 50.0), starts)
        assertEquals(KirtanTiming.rows(whole, n * KirtanTiming.FRAME).map { r -> listOf(r[0], r[1], r[2], r[3], r[0]) + r.drop(4) }, result.rows)
    }

    /**
     * From sound to rows, in overlapping windows: the same rows, so no frame is lost or heard twice. The stand-in for
     * the model hears nothing in the first and last two seconds of a window, where another window hears better.
     */
    @Test fun theTimerGivesTheSameRowsFromItsWindows() {
        val starts = mutableListOf<Double>()
        val model = standIn(frames, starts)
        val shares = mutableListOf<Double>()
        val shabad = lines.mapIndexed { k, line -> FamilyVoiceTimer.ShabadLine(id = 5000 + k, gurmukhi = line) }
        val result = FamilyVoiceTimer.timeShabad(CountingSource(duration), shabad, model, shares::add)
        assertEquals(duration, result.duration, 0.0)
        assertEquals(rows.map { r -> listOf(5000 + r[0], r[1], r[2], r[3], r[0]) + r.drop(4) }, result.rows)
        // The window at 100 seconds reaches the end, so none starts after it.
        assertEquals(listOf(0.0, 25.0, 50.0, 75.0, 100.0), starts)
        assertEquals("the share done only rises", shares.sorted(), shares)
        assertEquals(1.0, shares.last(), 0.0)
    }
}
