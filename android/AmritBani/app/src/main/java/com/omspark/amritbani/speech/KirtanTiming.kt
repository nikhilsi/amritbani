package com.omspark.amritbani.speech

import com.omspark.amritbani.logic.ReaderLogic
import java.text.Normalizer
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min

/**
 * Times a recording of one shabad, kirtan included (#804, docs/record-shabad-spec.md R1). Ported from iOS's
 * KirtanTiming.swift, itself a port of scripts/kirtan_timing.py, which explains the method.
 *
 * The kirtan model scores every letter piece 25 times a second. The shabad is known, so the best path through its own
 * pieces is found (a Viterbi search). It can stay, go on, or go from the end of any word to the start of any line or
 * word at a cost, since kirtan repeats lines and goes back to the rahao. A filler stands for instruments, talk and
 * anything else that isn't in the shabad. Where two moves cost the same, the one tried first wins, so the order of the
 * moves matters.
 */
object KirtanTiming {
    const val FRAME = 0.04          // seconds a frame of the model's scores lasts
    // What moving costs, in log-probability. The filler's is for each frame.
    const val NEXT = 1.0
    const val LINE = 3.0
    const val WORD = 6.0
    const val FILLER = 0.7
    const val DARK = 20.0           // seconds without the shabad before a line goes dark
    const val LEAST = 1.0           // seconds a line must last to light
    const val CLEAR = -0.7          // a piece is clearly heard within this of the model's best guess
    const val HEARD = 7             // pieces clearly heard for a line to light,
    const val SHARE = 0.4           // or this share of a short line
    private const val LOW = -1e9

    /**
     * The path's memory at most: 20 minutes of the longest shabads (400 lines), hours of an ordinary one. Never more
     * than half of what Android gives the app, which on many phones is 256 MB or less: asking for too much would close
     * the app. A recording past it plays without its lines lit.
     */
    val maxBytes: Int = min(150_000_000L, Runtime.getRuntime().maxMemory() / 2).toInt()

    // The shabad's words, as the model's letter pieces

    /** The model's pieces, each with its number. */
    fun index(vocab: List<String>): Map<String, Int> = vocab.withIndex().associate { (i, piece) -> piece to i }

    /** A line's spoken words, counted as the reader counts them, so the n-th word time is the n-th word. */
    fun spoken(gurmukhi: String): List<String> {
        val words = ReaderLogic.splitWords(gurmukhi)
        return ReaderLogic.spokenWordIndices(words, ReaderLogic.Script.GURMUKHI).map { words[it] }
    }

    /**
     * A word as pieces, the longest first. Characters the model doesn't have are left out. The text has ਸ਼ as one
     * character and the model as two, the letter and its dot, so the word is taken apart first.
     */
    fun pieces(word: String, index: Map<String, Int>): List<Int> {
        var rest = "\u2581" + Normalizer.normalize(word, Normalizer.Form.NFD).filter { it in '\u0A01'..'\u0A75' }
        val out = mutableListOf<Int>()
        while (rest.isNotEmpty()) {
            val length = (rest.length downTo 1).firstOrNull { rest.take(it) in index }
            if (length != null) out += index.getValue(rest.take(length))
            rest = rest.drop(length ?: 1)
        }
        return out
    }

    // The path

    /** A frame spent on a piece, and whether the piece was clearly heard in it. */
    class Step(val frame: Int, val piece: Int, val clear: Boolean)

    /**
     * The path, found frame by frame, so a long recording's scores are never held at once. `lines` has each line's
     * words, and each word's pieces. `blank` is the number of the model's "nothing here".
     */
    class Tracker(lines: List<List<List<Int>>>, private val blank: Int, maxBytes: Int = KirtanTiming.maxBytes) {
        private val count = lines.sumOf { words -> words.sumOf { it.size } }
        private val piece = IntArray(count)

        /** Each piece's line, and its word in that line. */
        val line = IntArray(count)
        val word = IntArray(count)

        /** Pieces in each line, and spoken words in each line. */
        val size = IntArray(lines.size) { li -> lines[li].sumOf { it.size } }
        val words = IntArray(lines.size) { lines[it].size }

        // For each piece: what it costs to jump to it and to go on to it, whether it ends a word, and whether it's the
        // same as the one before, which takes a blank between them.
        private val jump = DoubleArray(count)
        private val step = DoubleArray(count)
        private val ends = BooleanArray(count)
        private val same = BooleanArray(count)

        // The best score of a path that is now on each piece, in the blank after it, and in the filler.
        private var on = DoubleArray(count) { LOW }
        private var off = DoubleArray(count) { LOW }
        private var filler = 0.0
        private var newOn = DoubleArray(count)
        private var newOff = DoubleArray(count)

        // For each frame, half a byte a piece: two bits for how it was reached, one for how the blank after it was, one
        // for whether it was clearly heard. Then where a jump came from, and where the filler did. A place is a piece,
        // the blank after a piece (count more), or the filler (twice count).
        private val stride = (count + 1) / 2
        private val mostFrames = if (stride > 0) maxBytes / stride else 0
        private var codes = ByteArray(0)
        private var sources = IntArray(0)
        private var fillerSources = IntArray(0)
        private var frames = 0

        /** The recording is past the memory the path may take, so none of its lines light. */
        var tooLong = false
            private set

        init {
            var j = 0
            for ((li, lineWords) in lines.withIndex()) {
                val first = j
                for ((wn, ids) in lineWords.withIndex()) {
                    for ((k, p) in ids.withIndex()) {
                        val newLine = j == first
                        same[j] = j > 0 && piece[j - 1] == p
                        step[j] = if (newLine) NEXT else 0.0
                        jump[j] = if (newLine) LINE else if (k == 0) WORD else Double.POSITIVE_INFINITY
                        piece[j] = p
                        line[j] = li
                        word[j] = wn
                        ends[j] = k == ids.size - 1
                        j += 1
                    }
                }
            }
        }

        /** Room for this many frames, so a long recording doesn't take twice its memory while it grows. */
        fun expect(frames: Int) {
            val n = min(frames, mostFrames)
            if (n <= sources.size) return
            codes = codes.copyOf(n * stride)
            sources = sources.copyOf(n)
            fillerSources = fillerSources.copyOf(n)
        }

        /** One frame of log-probabilities, a value per piece. */
        fun feed(e: FloatArray) {
            if (count == 0 || tooLong) return
            if (frames == mostFrames) {
                tooLong = true
                codes = ByteArray(0)
                return
            }
            if (frames == sources.size) expect(max(1500, frames * 2))
            var loudest = e[0]
            for (score in e) if (score > loudest) loudest = score
            val top = loudest.toDouble()
            val silence = e[blank].toDouble()
            // The best word end to leave from.
            var end = 0
            var endScore = LOW * 2
            for (j in 0 until count) {
                if (!ends[j]) continue
                val v = max(on[j], off[j])
                if (v > endScore) {
                    end = j
                    endScore = v
                }
            }
            val from = if (on[end] >= off[end]) end else count + end
            val staysOut = filler >= endScore
            val leave = if (staysOut) filler else endScore
            val at = frames * stride
            for (j in 0 until count) {
                val s = e[piece[j]].toDouble()
                var best = on[j]
                var code = 0
                if (j > 0) {
                    val b = off[j - 1] - step[j]
                    if (b > best) {
                        best = b
                        code = 1
                    }
                    if (!same[j]) {
                        val c = on[j - 1] - step[j]
                        if (c > best) {
                            best = c
                            code = 2
                        }
                    }
                }
                val d = leave - jump[j]
                if (d > best) {
                    best = d
                    code = 3
                }
                newOn[j] = best + s
                if (on[j] > off[j]) {
                    newOff[j] = on[j] + silence
                    code = code or 4
                } else {
                    newOff[j] = off[j] + silence
                }
                if (s - top >= CLEAR) code = code or 8
                val half = if (j % 2 == 0) code else code shl 4
                codes[at + j / 2] = (codes[at + j / 2].toInt() or half).toByte()
            }
            sources[frames] = if (endScore >= filler) from else 2 * count
            fillerSources[frames] = if (staysOut) 2 * count else from
            frames += 1
            filler = leave + top - FILLER
            on = newOn.also { newOn = on }
            off = newOff.also { newOff = off }
        }

        /** Every frame spent on a piece, in time order. */
        fun path(): List<Step> {
            if (tooLong || frames == 0) return emptyList()
            // The best place to be at the end, then back from there a frame at a time.
            var place = 0
            var best = LOW * 2
            for (k in 0..2 * count) {
                val v = if (k < count) on[k] else if (k < 2 * count) off[k - count] else filler
                if (v > best) {
                    place = k
                    best = v
                }
            }
            val out = mutableListOf<Step>()
            for (t in frames - 1 downTo 0) {
                if (place == 2 * count) {
                    place = fillerSources[t]
                    continue
                }
                val j = place % count
                val both = codes[t * stride + j / 2].toInt()
                val code = (if (j % 2 == 0) both else both shr 4) and 15
                if (place >= count) {
                    if (code and 4 != 0) place = j
                    continue
                }
                out += Step(t, j, code and 8 != 0)
                when (code and 3) {
                    1 -> place = count + j - 1
                    2 -> place = j - 1
                    3 -> place = sources[t]
                }
            }
            out.reverse()
            return out
        }
    }

    // Rows, as the player takes them

    /** A word of a line, and the frame it starts in. */
    private class WordStart(val word: Int, val frame: Int)

    /** A line sung once through, without its words going back. */
    private class Pass(val line: Int, first: WordStart) {
        val words = mutableListOf(first)
        var last = first.frame
    }

    /**
     * [line, start, end, flag, word 2's start, ...] in time order, lines counted from 0. A line sung again is another
     * row, and so is one whose words go back. Flag 1 is dark.
     */
    fun rows(t: Tracker, duration: Double): List<List<Double>> {
        // The stretches of the path that stay on one line.
        val runs = mutableListOf<MutableList<Step>>()
        for (step in t.path()) {
            val last = runs.lastOrNull()?.last()
            if (last != null && t.line[last.piece] == t.line[step.piece] && seconds(step.frame - last.frame) <= DARK) {
                runs.last() += step
            } else {
                runs += mutableListOf(step)
            }
        }
        val passes = mutableListOf<Pass>()
        for (run in runs) {
            val pieces = t.size[t.line[run[0].piece]]
            val clearly = run.filter { it.clear }.distinctBy { it.piece }.size
            if (seconds(run.last().frame - run[0].frame) < LEAST || clearly < min(HEARD, ceil(SHARE * pieces).toInt())) continue
            var before: Int? = null
            for (s in run) {
                val word = t.word[s.piece]
                if (before == null || s.piece < before) {       // the start of a run, or the words go back
                    passes += Pass(t.line[s.piece], WordStart(word, s.frame))
                } else {
                    if (word != t.word[before]) passes.last().words += WordStart(word, s.frame)
                    passes.last().last = s.frame
                }
                before = s.piece
            }
        }
        val out = mutableListOf<List<Double>>()
        for ((i, pass) in passes.withIndex()) {
            val line = pass.line.toDouble()
            val start = seconds(pass.words[0].frame)
            val end = if (i + 1 < passes.size) seconds(passes[i + 1].words[0].frame) else duration
            val goesDark = end - seconds(pass.last) > DARK
            val litEnd = if (goesDark) seconds(pass.last) + 1 else end
            // A word not sung in this pass: with the next one that was, or at the end, so it never lights.
            val starts = (1 until t.words[pass.line]).map { w ->
                pass.words.firstOrNull { it.word >= w }?.let { seconds(it.frame) } ?: litEnd
            }
            out += listOf(line, round2(start), round2(litEnd), 0.0) + starts.map(::round2)
            if (goesDark) out += listOf(line, round2(litEnd), round2(end), 1.0)
        }
        return out
    }

    private fun seconds(frames: Int): Double = frames * FRAME

    /** To two decimals, the way the Python rounds, so the rows are the same. Times are never below zero. */
    private fun round2(x: Double): Double = floor(x * 100 + 0.5) / 100
}
