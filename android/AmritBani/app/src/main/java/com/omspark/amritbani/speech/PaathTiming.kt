package com.omspark.amritbani.speech

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sign
import kotlin.math.truncate

/**
 * Family voices: times a recited paath on the phone the way the pipeline timed the catalog's recordings. Ported from
 * iOS's PaathTiming.swift, itself a port of scripts/audio_tools.py's aligner, the calibrated rule a line passes by
 * (align_book_audio.passes) and the word step of scripts/word_timings.py. Plain data in, plain data out. Where two
 * moves cost the same, the one tried first wins, so the order of the moves matters.
 */
object PaathTiming {
    /** A heard word: its sound key (ASCII letters), and its start and end in seconds. */
    class Heard(val key: ByteArray, val start: Double, val end: Double) {
        val middle: Double get() = (start + end) / 2
    }

    /** A word of the text: its line and its sound key. */
    class Expected(val line: Int, val key: ByteArray)

    /** The heard words an expected word was matched to, first to last, and how unlike they are. */
    class Match(val first: Int, val last: Int, val cost: Double)

    /**
     * One line's place in the recording. `start` is null for a line the windowed aligner couldn't place. `guessed`
     * marks a line the whole-recording aligner spaced between its neighbors.
     */
    data class Place(val start: Double?, val end: Double?, val matched: Int, val words: Int, val guessed: Boolean)

    /** A timing row: flag 0 lights, flag 1 is dark. */
    data class Row(val line: Int, val start: Double, val end: Double, val flag: Int)

    const val GOOD_WORD = 0.45      // audio_tools.GOOD_WORD: a matched word counts at this cost or better
    const val BAR = 0.45            // import_timings.BAR: a line passes when its heard words match it this well
    const val PAD = 0.25            // word_timings.PAD
    const val MIN_SHARE = 0.5       // word_timings.MIN_SHARE
    const val MIN_GAP = 0.05        // word_timings.MIN_GAP
    const val MIN_WORD = 0.15       // word_timings.MIN_WORD

    private const val INF = Double.POSITIVE_INFINITY

    // Keys and cost

    private fun isLetter(c: Char) = c in 'A'..'Z' || c in 'a'..'z'

    /** BaniDB's Roman letters for a line as words, without punctuation or verse numbers (roman_words). */
    fun romanWords(line: String): List<String> =
        line.replace("(n)", "n").replace("(N)", "n")
            .splitAtSpaces()
            .map { token -> token.filter { isLetter(it) || it == '\'' } }
            .filter { it.isNotEmpty() }

    private fun String.splitAtSpaces(): List<String> {
        val out = mutableListOf<String>()
        var from = 0
        for (i in indices) {
            if (!this[i].isWhitespace()) continue
            out += substring(from, i)
            from = i + 1
        }
        return out + substring(from)
    }

    /** A line's sound keys, one per word that has one (line_keys). */
    fun lineKeys(roman: String): List<ByteArray> = keys(romanWords(roman)).filter { it.isNotEmpty() }

    /** Each Roman word's sound key. */
    fun keys(words: List<String>): List<ByteArray> = words.map { SoundKey.soundKey(it).toByteArray() }

    /** The spoken Roman words: those with a letter (word_timings.spoken_roman). */
    fun spokenRoman(roman: String): List<String> = romanWords(roman).filter { word -> word.any(::isLetter) }

    /** Several keys as one. */
    private fun join(keys: List<ByteArray>): ByteArray {
        val out = ByteArray(keys.sumOf { it.size })
        var at = 0
        for (k in keys) {
            k.copyInto(out, at)
            at += k.size
        }
        return out
    }

    private fun isVowel(c: Byte): Boolean = when (c.toInt().toChar()) {
        'a', 'e', 'i', 'o', 'u' -> true
        else -> false
    }

    /** Sandhi often adds or drops a, h, m and y, so they cost less to add or drop. */
    private fun indel(c: Byte): Double = when (c.toInt().toChar()) {
        'a', 'h', 'm', 'y' -> 0.3
        else -> 1.0
    }

    /** Normalized weighted edit distance between two sound keys: 0 the same, 1 unrelated (cost). */
    fun cost(a: ByteArray, b: ByteArray): Double {
        if (a.isEmpty() || b.isEmpty()) return 1.0
        val n = a.size
        val m = b.size
        var prev = DoubleArray(m + 1)
        for (j in 1..m) prev[j] = prev[j - 1] + indel(b[j - 1])
        var cur = DoubleArray(m + 1)
        for (i in 1..n) {
            val drop = indel(a[i - 1])
            cur[0] = prev[0] + drop
            for (j in 1..m) {
                val s = if (a[i - 1] == b[j - 1]) 0.0 else if (isVowel(a[i - 1]) && isVowel(b[j - 1])) 0.5 else 1.0
                cur[j] = min(min(prev[j - 1] + s, prev[j] + drop), cur[j - 1] + indel(b[j - 1]))
            }
            val swap = prev
            prev = cur
            cur = swap
        }
        return min(1.0, prev[m] / max(n, m))
    }

    // The whole-recording aligner

    /** How far from the even pace the whole-recording aligner looks, in words. */
    private fun band(expected: Int, heard: Int): Int = max(250, (0.15 * max(expected, heard)).toInt())

    /**
     * Banded word alignment of expected words to heard words: one to one, one to two, two to one (align_words). Returns
     * each expected word's match, or null. The iPhone keeps every row of costs; here a row is let go once no later one
     * needs it, which saves most of the memory and changes nothing else.
     */
    fun alignWords(exp: List<Expected>, got: List<Heard>): Array<Match?> {
        val n = exp.size
        val m = got.size
        val band = band(n, m)
        // Each word's key joined with the next one's, made once rather than at every step.
        val expPairs = Array(max(0, n - 1)) { exp[it].key + exp[it + 1].key }
        val gotPairs = Array(max(0, m - 1)) { got[it].key + got[it + 1].key }
        val none = DoubleArray(0)
        val lo = IntArray(n + 1)
        val costs = Array(n + 1) { none }
        val moves = Array(n + 1) { ByteArray(0) }           // 1: (1,1) 2: (1,2) 3: (2,1) 4: (1,0) 5: (0,1)
        fun get(i: Int, j: Int): Double {
            val k = j - lo[i]
            return if (k >= 0 && k < costs[i].size) costs[i][k] else INF
        }
        for (i in 0..n) {
            val center = (i.toDouble() * m / max(n, 1)).toInt()
            val a = max(0, center - band)
            val b = min(m, center + band)
            lo[i] = a
            costs[i] = DoubleArray(max(0, b - a + 1)) { INF }
            moves[i] = ByteArray(max(0, b - a + 1))
            if (i > 2) costs[i - 3] = none
            for (j in a..b) {
                if (i == 0 && j == 0) {
                    costs[i][j - a] = 0.0
                    continue
                }
                var best = INF
                var how = 0
                if (i > 0 && j > 0) {
                    val c = get(i - 1, j - 1) + cost(exp[i - 1].key, got[j - 1].key)
                    if (c < best) { best = c; how = 1 }
                }
                if (i > 0 && j > 1) {
                    val c = get(i - 1, j - 2) + cost(exp[i - 1].key, gotPairs[j - 2]) + 0.1
                    if (c < best) { best = c; how = 2 }
                }
                if (i > 1 && j > 0) {
                    val c = get(i - 2, j - 1) + cost(expPairs[i - 2], got[j - 1].key) + 0.1
                    if (c < best) { best = c; how = 3 }
                }
                if (i > 0) {
                    val c = get(i - 1, j) + 0.9
                    if (c < best) { best = c; how = 4 }
                }
                if (j > 0) {
                    val c = get(i, j - 1) + 0.7
                    if (c < best) { best = c; how = 5 }
                }
                if (how != 0) {
                    costs[i][j - a] = best
                    moves[i][j - a] = how.toByte()
                }
            }
        }
        var i = n
        var j = max(0, m - band)
        for (jj in max(0, m - band)..m) if (get(n, jj) < get(n, j)) j = jj
        val match = arrayOfNulls<Match>(n)
        while (i > 0 || j > 0) {
            val k = j - lo[i]
            if (k < 0 || k >= moves[i].size) break
            val di: Int
            val dj: Int
            when (moves[i][k].toInt()) {
                1 -> { di = 1; dj = 1 }
                2 -> { di = 1; dj = 2 }
                3 -> { di = 2; dj = 1 }
                4 -> { di = 1; dj = 0 }
                5 -> { di = 0; dj = 1 }
                else -> return match
            }
            if (di > 0 && dj > 0) {
                val c = cost(if (di == 2) expPairs[i - 2] else exp[i - 1].key, if (dj == 2) gotPairs[j - 2] else got[j - 1].key)
                for (e in i - di until i) match[e] = Match(j - dj, j - 1, c)
            }
            i -= di
            j -= dj
        }
        return match
    }

    /** Every word of these lines with its line. */
    private fun expected(keys: List<List<ByteArray>>): List<Expected> =
        keys.flatMapIndexed { line, ks -> ks.map { Expected(line, it) } }

    /**
     * Every line's place in one recording from its heard words (line_starts). Lines with no matched word are spaced
     * evenly between their neighbors and marked guessed.
     */
    fun lineStarts(romans: List<String>, got: List<Heard>): List<Place> {
        val keys = romans.map(::lineKeys)
        val exp = expected(keys)
        val match = if (exp.isEmpty() || got.isEmpty()) arrayOfNulls<Match>(exp.size) else alignWords(exp, got)
        val n = romans.size
        val starts = arrayOfNulls<Double>(n)
        val ends = arrayOfNulls<Double>(n)
        val matched = IntArray(n)
        for ((k, found) in match.withIndex()) {
            if (found == null || found.cost > GOOD_WORD) continue
            val li = exp[k].line
            matched[li] += 1
            if (starts[li] == null) starts[li] = got[found.first].start
            ends[li] = got[found.last].end
        }
        val guessed = starts.map { it == null }
        var i = 0
        while (i < n) {
            if (starts[i] != null) {
                i += 1
                continue
            }
            var j = i
            while (j < n && starts[j] == null) j += 1
            val before = if (i > 0) ends[i - 1] else null
            val lo = before ?: 0.0
            val hi = if (j < n) starts[j]!! else lo + 3.0 * (j - i)
            for (k in i until j) {
                starts[k] = lo + (hi - lo) * (k - i) / (j - i)
                ends[k] = lo + (hi - lo) * (k - i + 1) / (j - i)
            }
            i = j
        }
        return List(n) { Place(starts[it], ends[it], matched[it], keys[it].size, guessed[it]) }
    }

    /**
     * The calibrated rule (align_book_audio.passes): at least half the line's words matched, and the words heard
     * between its start and end match it at BAR or better and no worse than either neighbor. `lineKeys` are each line's
     * keys joined.
     */
    fun passes(lineKeys: List<ByteArray>, k: Int, place: Place, got: List<Heard>): Boolean {
        val start = place.start ?: return false
        val end = place.end ?: return false
        if (place.matched * 2 < place.words) return false
        val heard = join(heardIn(got, start, end).map { it.key })
        val c = cost(heard, lineKeys[k])
        var rival = 1.0
        for (j in listOf(k - 1, k + 1)) {
            if (j in lineKeys.indices && !lineKeys[j].contentEquals(lineKeys[k])) rival = min(rival, cost(heard, lineKeys[j]))
        }
        return c <= BAR && c <= rival
    }

    // The windowed aligner, for long recordings

    /**
     * One window of heard words against a stretch of expected words that may run past what the window recites, banded
     * around the pace (align_window). Returns each expected word's match, or null.
     */
    fun alignWindow(exp: List<Expected>, got: List<Heard>, band: Int = 300, rate: Double = 1.0, freeStart: Int = 0): Array<Match?> {
        val n = exp.size
        val m = got.size
        val match = arrayOfNulls<Match>(n)
        if (n == 0 || m == 0) return match
        val width = 2 * band + 1
        fun first(j: Int): Int = (j * rate).toInt() - band
        var prev = DoubleArray(width) { INF }
        for (k in 0 until width) {
            val i = first(0) + k
            if (i in 0..n) prev[k] = if (i <= freeStart) 0.0 else 0.9 * (i - freeStart)
        }
        val back = ArrayList<ByteArray>(m)
        for (j in 1..m) {
            val f = first(j)
            val fp = first(j - 1)
            val row = DoubleArray(width) { INF }
            val moves = ByteArray(width)
            val gk = got[j - 1].key
            for (k in 0 until width) {
                val i = f + k
                if (i < 0 || i > n) continue
                var b = INF
                var how = 0
                var kp = i - fp                                     // heard word j skipped as noise
                if (kp in 0 until width && prev[kp] + 0.7 < b) {
                    b = prev[kp] + 0.7
                    how = 1
                }
                kp = i - 1 - fp                                     // expected word i matched by heard word j
                if (i > 0 && kp in 0 until width && prev[kp] < INF) {
                    val c = prev[kp] + cost(exp[i - 1].key, gk)
                    if (c < b) {
                        b = c
                        how = 2
                    }
                }
                if (i > 0 && k > 0 && row[k - 1] + 0.9 < b) {       // expected word i skipped
                    b = row[k - 1] + 0.9
                    how = 3
                }
                row[k] = b
                moves[k] = how.toByte()
            }
            back += moves
            prev = row
        }
        var k = 0
        for (kk in 0 until width) if (prev[kk] < prev[k]) k = kk
        if (prev[k] == INF) return match
        var i = first(m) + k
        var j = m
        while (j > 0) {
            val at = i - first(j)
            when (if (at in 0 until width) back[j - 1][at].toInt() else 0) {
                2 -> {
                    match[i - 1] = Match(j - 1, j - 1, cost(exp[i - 1].key, got[j - 1].key))
                    i -= 1
                    j -= 1
                }
                1 -> j -= 1
                3 -> i -= 1
                else -> return match
            }
        }
        return match
    }

    /**
     * Where in a stretch of expected words a window's first `head` heard words begin (find_footing): a quick
     * two-letter overlap every `step` words, then the exact cost on the best eight.
     */
    fun findFooting(exp: List<Expected>, got: List<Heard>, head: Int = 40, step: Int = 3): Int {
        val heard = join(got.take(head).map { it.key })
        if (heard.isEmpty() || exp.size <= head) return 0
        fun stretch(at: Int): ByteArray = join(exp.subList(at, at + head).map { it.key })
        fun pairs(s: ByteArray): Set<Int> = (0 until s.size - 1).mapTo(HashSet()) { (s[it].toInt() shl 8) or s[it + 1].toInt() }
        val hg = pairs(heard)
        val rough = (0..exp.size - head step step).map { at ->
            val g = pairs(stretch(at))
            val both = hg.count { it in g }
            both.toDouble() / max(1, hg.size + g.size - both) to at
        }
        val best = rough.sortedWith(compareByDescending<Pair<Double, Int>> { it.first }.thenByDescending { it.second }).take(8)
        var pick = best.first().second
        var pickCost = cost(heard, stretch(pick))
        for ((_, at) in best.drop(1)) {
            val c = cost(heard, stretch(at))
            if (c < pickCost) {
                pick = at
                pickCost = c
            }
        }
        return pick
    }

    /**
     * Line places for a long recording, aligned in windows of `window` seconds overlapping by `overlap`
     * (long_line_starts). Each window gets the stretch of lines from the last line placed, sized by the pace, which
     * each window's matches refine. `start` is null for a line it couldn't place.
     */
    fun longLineStarts(romans: List<String>, got: List<Heard>, window: Double = 600.0, overlap: Double = 60.0): List<Place> {
        val keys = romans.map(::lineKeys)
        val n = romans.size
        val out = keys.map { Place(null, null, 0, it.size, false) }.toMutableList()
        val endTime = got.lastOrNull()?.end ?: return out
        var t0 = 0.0
        var cur = 0
        var rate = 1.0
        while (t0 < endTime && cur < n) {
            val t1 = t0 + window
            val g = got.filter { t0 <= it.start && it.start < t1 }
            val last = t1 >= endTime
            if (g.isNotEmpty()) {
                val need = (g.size * rate * 1.4).toInt() + 60
                var exp = mutableListOf<Expected>()
                var li = max(0, cur - 3)
                while (li < n && exp.size < need + 400) {
                    for (key in keys[li]) exp += Expected(li, key)
                    li += 1
                }
                // The window's footing, so a window after a stretch the recognizer missed doesn't start behind.
                val atWord = findFooting(exp, g)
                exp = exp.drop(max(0, atWord - 40)).take(need + 80).toMutableList()
                val match = alignWindow(exp, g, band = 300, rate = rate, freeStart = 80)
                // The good matches as (heard word, expected word), in the order heard.
                val good = match.withIndex().filter { (_, found) -> found != null && found.cost <= GOOD_WORD }
                    .map { (ei, found) -> found!!.first to ei }
                    .sortedWith(compareBy({ it.first }, { it.second }))
                val keepUntil = if (last) INF else t1 - overlap
                var furthest: Int? = null
                for ((gi, ei) in good) {
                    val line = exp[ei].line
                    val start = g[gi].start
                    val end = g[gi].end
                    if (start >= keepUntil) continue                // the next window places it, with more context
                    val place = out[line]
                    out[line] = place.copy(start = min(place.start ?: start, start), end = max(place.end ?: end, end),
                                           matched = place.matched + 1)
                    furthest = max(furthest ?: line, line)
                }
                if (good.size >= 20) {
                    val (g0, e0) = good.first()
                    val (g1, e1) = good.last()
                    if (g1 > g0) rate = min(3.0, max(0.3, 0.5 * rate + 0.5 * (e1 - e0) / (g1 - g0)))
                }
                if (furthest != null) cur = max(cur, furthest + 1)
            }
            t0 = t1 - overlap
        }
        return out
    }

    // A whole recording, as align_book_audio times one

    const val MIN_HEARD = 0.25      // calibrate_timing.MIN_HEARD: a recognizer that heard less isn't used

    /**
     * The whole-recording aligner's grid, beyond which a try is skipped, as on the iPhone. That's about 40 minutes of
     * paath; longer recordings get the windowed aligner only.
     */
    const val MAX_CELLS = 11_000_000

    /**
     * Each line's start when it lights, else null (align_book_audio.lit_starts with one recognizer): placed by the
     * windowed aligner, or the whole-recording one when `whole`; lit when it passes the calibrated rule, and the words
     * heard are at least MIN_HEARD of those expected up to the last line that passes; then only the longest run whose
     * starts rise with the text.
     */
    fun litStarts(romans: List<String>, got: List<Heard>, whole: Boolean): List<Double?> {
        if (got.isEmpty()) return romans.map { null }
        val places = if (whole) lineStarts(romans, got) else longLineStarts(romans, got)
        val keys = romans.map(::lineKeys)
        val joined = keys.map(::join)
        val ok = romans.indices.map { passes(joined, it, places[it], got) }
        val expected = keys.take(ok.lastIndexOf(true) + 1).sumOf { it.size }
        if (got.size < MIN_HEARD * expected) return romans.map { null }
        return inOrder(romans.indices.map { if (ok[it]) places[it].start else null })
    }

    /** Keeps the longest run of lit lines whose starts rise with the text, and darks the rest (in_order). */
    fun inOrder(starts: List<Double?>): List<Double?> {
        val lit = starts.indices.filter { starts[it] != null }
        val tails = mutableListOf<Double>()
        val tailAt = mutableListOf<Int>()
        val back = arrayOfNulls<Int>(lit.size)
        for ((n, line) in lit.withIndex()) {
            val start = starts[line]!!
            var lo = 0
            var hi = tails.size
            while (lo < hi) {
                val mid = (lo + hi) / 2
                if (tails[mid] < start) lo = mid + 1 else hi = mid
            }
            back[n] = if (lo > 0) tailAt[lo - 1] else null
            if (lo == tails.size) {
                tails += start
                tailAt += n
            } else {
                tails[lo] = start
                tailAt[lo] = n
            }
        }
        val keep = mutableSetOf<Int>()
        var n = tailAt.lastOrNull()
        while (n != null) {
            keep += lit[n]
            n = back[n]
        }
        return starts.mapIndexed { line, start -> if (line in keep) start else null }
    }

    /** A line's start before the rows are put in order. */
    private class Timed(val line: Int, val start: Double, val flag: Int)

    /**
     * Timing rows from the lit starts (align_book_audio.entries): flag 0 lights; the dark lines between lit ones
     * (flag 1) share the time around them by words, so the highlight goes off there and a tap has somewhere to play.
     * With `head`, so do the lines before the first lit one, from 0:00. Starts rise; each row ends at the next start,
     * at most two minutes on.
     */
    fun entries(words: List<Int>, starts: List<Double?>, duration: Double, head: Boolean): List<Row> {
        val lit = starts.indices.filter { starts[it] != null }
        if (lit.isEmpty()) return emptyList()
        val timed = mutableListOf<Timed>()
        fun share(first: Int, last: Int, t0: Double, t1: Double, flagFirst: Int) {
            val weights = (first..last).map { max(1, words[it]) }
            val total = weights.sum()
            var t = t0
            for ((k, w) in weights.withIndex()) {
                timed += Timed(first + k, round2(t), if (k == 0) flagFirst else 1)
                t += (t1 - t0) * w / total
            }
        }
        if (head && lit.first() > 0) share(0, lit.first() - 1, 0.0, starts[lit.first()]!!, 1)
        for ((a, b) in lit.zipWithNext()) share(a, b - 1, starts[a]!!, starts[b]!!, 0)
        timed += Timed(lit.last(), starts[lit.last()]!!, 0)
        // Starts must rise: dark lines with no time of their own give way to the lit lines.
        val rising = mutableListOf<Timed>()
        for (entry in timed) {
            if (rising.isNotEmpty() && entry.start <= rising.last().start) {
                if (entry.flag == 1) continue
                while (rising.isNotEmpty() && rising.last().flag == 1 && entry.start <= rising.last().start) {
                    rising.removeAt(rising.lastIndex)
                }
                if (rising.isNotEmpty() && entry.start <= rising.last().start) continue
            }
            rising += entry
        }
        return rising.mapIndexed { n, e ->
            val next = if (n + 1 < rising.size) rising[n + 1].start else duration
            Row(e.line, e.start, min(next, e.start + 120), e.flag)
        }
    }

    /**
     * A family recording's timing rows, rounded as the timing files are (FamilyVoiceTimer): lit_starts on three tries,
     * keeping the one that lights the most lines (the first on a tie): the windowed aligner on every line; the
     * whole-recording aligner on the lines up to the last one the windowed pass lit; the whole-recording aligner on
     * every line. Lines the reciter never said (a length the family doesn't recite) wreck the whole-recording aligner
     * but not the windowed one, and the windowed one loses lines on long recordings that the whole-recording one
     * keeps. Then entries.
     */
    fun familyRows(romans: List<String>, got: List<Heard>, duration: Double): List<Row> {
        var best = litStarts(romans, got, whole = false)
        val words = romans.map { lineKeys(it).size }
        fun affordable(n: Int): Boolean {
            val count = words.take(n).sum()
            return count.toLong() * (2 * band(count, got.size) + 1) <= MAX_CELLS
        }
        val lastLit = best.indexOfLast { it != null }
        val tries = if (lastLit >= 0 && lastLit + 1 < romans.size) listOf(lastLit + 1, romans.size) else listOf(romans.size)
        for (n in tries.filter(::affordable)) {
            val again = litStarts(romans.take(n), got, whole = true) + List(romans.size - n) { null }
            if (again.count { it != null } > best.count { it != null }) best = again
        }
        return entries(words, best, duration, head = true).map { it.copy(start = round2(it.start), end = round2(it.end)) }
    }

    /** To two decimals, halves away from zero as Swift rounds. Kotlin's own round takes halves to even. */
    fun round2(x: Double): Double {
        val y = x * 100
        val whole = truncate(y)
        return (if (abs(y - whole) >= 0.5) whole + sign(y) else whole) / 100
    }

    // Word starts

    /** The heard words whose middle falls inside the span, a pad either side (word_timings.heard_in). */
    fun heardIn(got: List<Heard>, start: Double, end: Double): List<Heard> =
        got.filter { start - PAD <= it.middle && it.middle <= end + PAD }

    /**
     * Each word's heard start, or null (match_words). Two words matched to one heard word share it, so the second gets
     * null.
     */
    fun matchWords(words: List<String>, heard: List<Heard>): List<Double?> {
        val exp = keys(words).map { Expected(0, it) }
        if (heard.isEmpty() || exp.all { it.key.isEmpty() }) return words.map { null }
        val match = alignWords(exp, heard)
        var lastHeard: Int? = null
        return exp.indices.map { k ->
            val found = match[k]
            if (found == null || exp[k].key.isEmpty() || found.cost > GOOD_WORD || found.first == lastHeard) return@map null
            lastHeard = found.first
            heard[found.first].start
        }
    }

    /**
     * Every word's start, and how many of words 2 to n were placed from hearing (place_words): word 1 at the line's
     * start, a matched word where it was heard when that's in order and inside the line, the rest between their
     * neighbors by length in letters.
     */
    fun placeWords(words: List<String>, heardStarts: List<Double?>, start: Double, end: Double): Pair<List<Double>, Int> {
        val n = words.size
        val out = arrayOfNulls<Double>(n)
        out[0] = start
        var prev = start
        var heard = 0
        for (k in 1 until n) {
            val s = heardStarts[k] ?: continue
            if (prev + MIN_GAP <= s && s <= end - MIN_GAP) {
                out[k] = s
                prev = s
                heard += 1
            }
        }
        val weight = words.map { max(1, it.count(::isLetter)) }
        var k = 0
        while (k < n) {
            if (out[k] != null) {
                k += 1
                continue
            }
            val a = k - 1
            var b = k
            while (b < n && out[b] == null) b += 1
            val lo = out[a]!!
            val hi = if (b < n) out[b]!! else end
            val total = weight.subList(a, b).sum()
            for (j in k until b) out[j] = lo + (hi - lo) * weight.subList(a, j).sum() / total
            k = b
        }
        return out.map { it!! } to heard
    }

    /**
     * Keeps every word lit at least `gap` seconds, word 1 staying at the line's start (spread). Null when the line is
     * too short to give each word that long.
     */
    fun spread(starts: List<Double>, end: Double, gap: Double = MIN_WORD): List<Double>? {
        val n = starts.size
        if (end - starts[0] < n * gap) return null
        val out = starts.toDoubleArray()
        for (k in 1 until n) out[k] = max(out[k], out[k - 1] + gap)
        var limit = end - gap
        for (k in n - 1 downTo 1) {
            out[k] = min(out[k], limit)
            limit = out[k] - gap
        }
        return out.toList()
    }

    /**
     * A lit line's word starts from the words heard, or null when it should light as a whole line
     * (word_timings.time_entry with one recognizer). `words` are its spoken Roman words, two or more.
     */
    fun wordStarts(words: List<String>, start: Double, end: Double, got: List<Heard>): List<Double>? {
        if (words.size < 2) return null
        val (placed, heard) = placeWords(words, matchWords(words, heardIn(got, start, end)), start, end)
        return if (heard >= MIN_SHARE * (words.size - 1)) spread(placed, end) else null
    }
}
