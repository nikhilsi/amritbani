package com.omspark.amritbani.speech

import java.io.DataInputStream
import java.io.InputStream
import kotlin.math.abs
import kotlin.math.ln
import kotlin.math.max

/**
 * Finds the shabad from words heard in kirtan, ported from iOS's KirtanSearch.swift (docs/listen-spec.md), which is
 * Kirtan Saathi's method (MIT) over the pipeline's sound keys:
 * 1. Letter triples of what was heard, each weighted by how rare it is, pick the 300 best lines. Triples in more than
 *    4% of lines are ignored.
 * 2. Their shabads, the first 80, are the candidates.
 * 3. Each candidate is checked by a local alignment against its own text. The alignment may jump back to the start of
 *    any line or word, so repeats and returns to the rahao are explained. A shabad of more than 48 lines is checked on
 *    the 8 lines around each candidate line.
 * 4. A shabad scores the share of what was heard that its text explains.
 *
 * The answers are the iPhone's. The data sits in plain number arrays, so it takes about a tenth of the memory.
 * Nothing changes once it's built, so any thread can search.
 */
class KirtanSearch private constructor(
    private val ids: IntArray,
    private val shabadOf: IntArray,
    /** Where each line's keys start in `text`, one more for the end. */
    private val offsets: IntArray,
    /** Every line's sound keys, a to z with a space between words. */
    private val text: ByteArray,
) {
    /** A shabad found. `lineId` is where the best alignment ends: the line being sung most recently. */
    data class Result(val shabad: Int, val score: Double, val lineId: Int)

    /** The lines with triple t are postings[postingStart[t]] up to postingStart[t + 1]. Common triples have none. */
    private val postingStart = IntArray(TRIPLES + 1)
    private val postings: IntArray

    /** How much finding a triple counts: the rarer, the more. 0 for a common triple or one no line has. */
    private val weight = DoubleArray(TRIPLES)

    /** Every line, by shabad and then in book order: the shabad in the high half, the line in the low half. */
    private val linesByShabad = LongArray(ids.size) { (shabadOf[it].toLong() shl 32) or it.toLong() }.apply { sort() }

    init {
        val lineCount = IntArray(TRIPLES)
        forEachTriple { _, t -> lineCount[t] += 1 }
        val n = ids.size.toDouble()
        for (t in 0 until TRIPLES) {
            val searched = lineCount[t] > 0 && lineCount[t] <= MAX_DOCUMENT_SHARE * n
            if (searched) weight[t] = ln(n / lineCount[t])
            postingStart[t + 1] = postingStart[t] + if (searched) lineCount[t] else 0
        }
        postings = IntArray(postingStart[TRIPLES])
        val next = postingStart.copyOf()
        forEachTriple { line, t -> if (weight[t] > 0) postings[next[t]++] = line }
    }

    /** Calls `body` once for each different letter triple of each line, in book order. Triples run across words. */
    private inline fun forEachTriple(body: (line: Int, triple: Int) -> Unit) {
        val seenIn = IntArray(TRIPLES) { -1 }
        for (line in ids.indices) {
            var letters = 0
            var t = 0
            for (at in offsets[line] until offsets[line + 1]) {
                val c = code(text[at])
                if (c < 0) continue
                t = (t * 26 + c) % TRIPLES
                letters += 1
                if (letters >= 3 && seenIn[t] != line) {
                    seenIn[t] = line
                    body(line, t)
                }
            }
        }
    }

    /**
     * The three best shabads for these heard words (each a sound key), best first. Empty when too little was heard to
     * search.
     */
    fun find(heard: List<String>, top: Int = 3): List<Result> {
        val q = heard.flatMap { codes(it) }.toIntArray()
        if (q.size < 3) return emptyList()
        val candidates = candidateLines(q)
        val shabads = candidates.map { shabadOf[it] }.distinct().take(CANDIDATE_SHABADS)
        val querySelf = max(QUERY_FLOOR, q.sumOf { SELF_SCORE[it] })
        val ranked = shabads.map { s ->
            var lines = linesOf(s)
            if (lines.size > MAX_REF_LINES) {
                val hits = candidates.filter { shabadOf[it] == s }
                lines = lines.filter { line -> hits.any { abs(it - line) <= NEIGHBORHOOD } }
            }
            val (best, endLine) = align(q, lines)
            Result(s, best / querySelf, ids[endLine ?: lines.firstOrNull() ?: 0])
        }
        return ranked.sortedWith(compareByDescending<Result> { it.score }.thenByDescending { it.shabad }).take(top)
    }

    /** The lines that share the most, and the rarest, triples with what was heard, best first. */
    private fun candidateLines(q: IntArray): List<Int> {
        val score = DoubleArray(ids.size)
        for (t in triples(q).distinct()) {
            for (k in postingStart[t] until postingStart[t + 1]) score[postings[k]] += weight[t]
        }
        // Keeps the best lines in order as it goes. The sums are rounded, halves to even, so they don't depend on the
        // order they were added in; a line goes after those with the same rank, so ties stay in book order.
        val best = IntArray(CANDIDATE_LINES)
        val rank = DoubleArray(CANDIDATE_LINES)
        var count = 0
        for (line in score.indices) {
            if (score[line] == 0.0) continue
            val r = Math.rint(score[line] * 1e9)
            if (count == CANDIDATE_LINES && r <= rank[count - 1]) continue
            var at = if (count < CANDIDATE_LINES) count++ else count - 1
            while (at > 0 && rank[at - 1] < r) {
                rank[at] = rank[at - 1]
                best[at] = best[at - 1]
                at -= 1
            }
            rank[at] = r
            best[at] = line
        }
        return best.take(count)
    }

    /** A shabad's lines, in book order. */
    private fun linesOf(shabad: Int): List<Int> {
        val first = linesByShabad.binarySearch(shabad.toLong() shl 32).let { if (it < 0) -it - 1 else it }
        val lines = mutableListOf<Int>()
        var k = first
        while (k < linesByShabad.size && (linesByShabad[k] shr 32).toInt() == shabad) lines += linesByShabad[k++].toInt()
        return lines
    }

    // Alignment

    /**
     * The best local alignment score of the query against these lines, with jumps back to a line start (RESTART_LINE)
     * or a word start (RESTART_WORD), and the line where that best alignment ends.
     */
    private fun align(q: IntArray, lines: List<Int>): Pair<Double, Int?> {
        val size = lines.sumOf { offsets[it + 1] - offsets[it] }
        val ref = IntArray(size)
        val restart = DoubleArray(size)
        val lineAt = IntArray(size)
        var n = 0
        for (line in lines) {
            var jump = RESTART_LINE
            for (at in offsets[line] until offsets[line + 1]) {
                val c = code(text[at])
                if (c < 0) {                                        // the space before the next word
                    jump = RESTART_WORD
                    continue
                }
                ref[n] = c
                restart[n] = jump
                lineAt[n] = line
                jump = Double.POSITIVE_INFINITY
                n += 1
            }
        }
        if (n == 0) return 0.0 to null
        val cum = DoubleArray(n + 1)                                // cumulative gap cost along the reference
        for (j in 0 until n) cum[j + 1] = cum[j] + GAP[ref[j]]
        var hPrev = DoubleArray(n + 1)
        var h = DoubleArray(n + 1)
        var rPrev = 0.0
        var best = 0.0
        var bestAt = -1
        for (qc in q) {
            val row = qc * 26
            val gapQ = GAP[qc]
            h[0] = 0.0
            for (j in 0 until n) {
                val sub = SUB[row + ref[j]]
                val c = max(max(hPrev[j] + sub, hPrev[j + 1] + gapQ), 0.0)
                h[j + 1] = max(c, rPrev - restart[j] + sub)         // jump back to a line or word start
            }
            // A skipped reference letter costs its gap: h[j] = max over k <= j of h[k] + the gaps between.
            var run = Double.NEGATIVE_INFINITY
            var rowBest = Double.NEGATIVE_INFINITY
            var rowAt = 0
            for (j in 0..n) {
                run = max(run, h[j] - cum[j])
                h[j] = run + cum[j]
                if (h[j] > rowBest) {
                    rowBest = h[j]
                    rowAt = j
                }
            }
            rPrev = rowBest
            if (rowBest > best) {
                best = rowBest
                bestAt = rowAt
            }
            val swap = hPrev
            hPrev = h
            h = swap
        }
        return best to if (bestAt > 0) lineAt[bestAt - 1] else null
    }

    companion object {
        const val CANDIDATE_LINES = 300
        const val CANDIDATE_SHABADS = 80
        const val MAX_REF_LINES = 48
        const val NEIGHBORHOOD = 8
        const val MAX_DOCUMENT_SHARE = 0.04
        const val RESTART_LINE = 0.8
        const val RESTART_WORD = 2.0
        const val QUERY_FLOOR = 10.0

        /** A shabad is "likely" when it leads the second by more than this (about 97% right in the trials). */
        const val LIKELY_LEAD = 0.10

        /** Every triple of the letters a to z. */
        private const val TRIPLES = 26 * 26 * 26

        /** Reads kirtan.bin, which the build writes (buildSrc, AppData.kt), and gets it ready to search. */
        fun load(stream: InputStream): KirtanSearch = DataInputStream(stream.buffered(1 shl 16)).use { d ->
            val n = d.readInt()
            val ids = IntArray(n) { d.readInt() }
            val shabads = IntArray(n) { d.readInt() }
            val offsets = IntArray(n + 1) { d.readInt() }
            KirtanSearch(ids, shabads, offsets, ByteArray(offsets[n]).also { d.readFully(it) })
        }

        /**
         * Heard words to the keys the search takes: each word's sound key, empty keys dropped, and a word held over
         * and over (a sung syllable) kept at most twice in a row, as the trials did.
         */
        fun heardKeys(words: List<String>): List<String> {
            val keys = mutableListOf<String>()
            for (w in words) {
                val k = SoundKey.key(w)
                if (k.isEmpty()) continue
                if (keys.size >= 2 && keys[keys.size - 1] == k && keys[keys.size - 2] == k) continue
                keys += k
            }
            return keys
        }

        /** The lead of the first result over the second: the "likely" test. */
        fun lead(results: List<Result>): Double {
            val first = results.firstOrNull() ?: return 0.0
            return first.score - (if (results.size > 1) results[1].score else 0.0)
        }

        // Letters and scores (Kirtan Saathi's align.ts)

        /** A letter's number, 0 to 25, or -1 for anything but a to z. */
        private fun code(b: Byte): Int = if (b in 97..122) b - 97 else -1

        private fun codes(key: String): List<Int> = key.filter { it in 'a'..'z' }.map { it - 'a' }

        private fun triples(c: IntArray): List<Int> = (0..c.size - 3).map { c[it] * 676 + c[it + 1] * 26 + c[it + 2] }

        private val VOWELS: Set<Int> = "aeiou".map { it - 'a' }.toSet()
        private val GAP = DoubleArray(26) { if (it in VOWELS) -0.25 else -0.6 }
        private val SELF_SCORE = DoubleArray(26) { if (it in VOWELS) 0.5 else 1.0 }

        /** The score for hearing one letter where the text has another. */
        private val SUB = DoubleArray(26 * 26).also { table ->
            for (a in 0 until 26) for (b in 0 until 26) {
                val va = a in VOWELS
                val vb = b in VOWELS
                table[a * 26 + b] = when {
                    a == b -> if (va) 0.5 else 1.0
                    va != vb -> -0.55
                    else -> if (va) -0.25 else -0.55
                }
            }
            // The sound keys already fold aspiration and most spelling; these are the sung confusions left.
            for (pair in listOf("bp", "kg", "cj", "td", "bv", "rd", "yj", "nm", "ei", "ou")) {
                val a = pair[0] - 'a'
                val b = pair[1] - 'a'
                val s = if (a in VOWELS) 0.15 else 0.4
                table[a * 26 + b] = s
                table[b * 26 + a] = s
            }
        }
    }
}
