package com.omspark.amritbani.speech

/**
 * Learn: marks each word of a line a learner recited, ported from iOS's LearnScorer.swift (docs/learn-spec.md). The
 * line's spoken Roman words go to sound keys, as the timing's do, and are aligned with what the kirtan model heard,
 * strictly: one heard word can't stand for two expected words, so a skipped word can't hide in its neighbor. A word is
 * Right at a cost of BAR or less. Words the model can't hear in the voice's own line are Not checked and never count
 * against the learner.
 */
object LearnScorer {
    enum class Mark {
        Right,
        Slipped,

        /** Not heard at all: the learner left it out. */
        Skipped,
        NotChecked,
    }

    /** The one thing to tell the learner about a take. `word` counts from 0. */
    sealed interface Tip {
        data class Skipped(val word: Int) : Tip
        data class Slipped(val word: Int) : Tip
        data object EndedEarly : Tip
        data object AllRight : Tip

        /** The take had no words in it. */
        data object NothingHeard : Tip

        /** None of the line's words can be checked: nothing to mark, and the line can't be learned this way. */
        data object CantCheck : Tip
    }

    data class Score(val marks: List<Mark>, val tip: Tip)

    /** Tuned on the Mac trial. */
    const val BAR = 0.45

    /**
     * Each expected word's cost against the heard words, or null when no heard word was matched to it
     * (learn_trial.align_strict): one to one, one expected word heard as two pieces, or skipped either way. On a tie
     * the move tried first wins.
     */
    fun costs(expected: List<ByteArray>, heard: List<ByteArray>): List<Double?> {
        val n = expected.size
        val m = heard.size
        if (n == 0) return emptyList()
        if (m == 0) return expected.map { null }
        val d = Array(n + 1) { DoubleArray(m + 1) { Double.POSITIVE_INFINITY } }
        val how = Array(n + 1) { IntArray(m + 1) }          // 1 (1,1) 2 (1,2) 3 (1,0) 4 (0,1)
        d[0][0] = 0.0
        for (i in 0..n) for (j in 0..m) {
            if (i == 0 && j == 0) continue
            var best = Double.POSITIVE_INFINITY
            var move = 0
            if (i > 0 && j > 0) {
                val c = d[i - 1][j - 1] + PaathTiming.cost(expected[i - 1], heard[j - 1])
                if (c < best) { best = c; move = 1 }
            }
            if (i > 0 && j > 1) {
                val c = d[i - 1][j - 2] + PaathTiming.cost(expected[i - 1], heard[j - 2] + heard[j - 1]) + 0.1
                if (c < best) { best = c; move = 2 }
            }
            if (i > 0) {
                val c = d[i - 1][j] + 0.9
                if (c < best) { best = c; move = 3 }
            }
            if (j > 0) {
                val c = d[i][j - 1] + 0.7
                if (c < best) { best = c; move = 4 }
            }
            d[i][j] = best
            how[i][j] = move
        }
        val out = arrayOfNulls<Double>(n)
        var i = n
        var j = m
        while (i > 0 || j > 0) {
            when (how[i][j]) {
                1 -> {
                    out[i - 1] = PaathTiming.cost(expected[i - 1], heard[j - 1])
                    i -= 1
                    j -= 1
                }
                2 -> {
                    out[i - 1] = PaathTiming.cost(expected[i - 1], heard[j - 2] + heard[j - 1])
                    i -= 1
                    j -= 2
                }
                3 -> i -= 1
                4 -> j -= 1
                else -> break
            }
        }
        return out.toList()
    }

    /** The line's spoken Roman words as sound keys. */
    fun keys(words: List<String>): List<ByteArray> = PaathTiming.keys(words)

    /** The heard words as sound keys, empty ones dropped. */
    fun heardKeys(words: List<HeardWord>): List<ByteArray> =
        words.map { SoundKey.key(it.text).toByteArray() }.filter { it.isNotEmpty() }

    /** The words the model can't hear reliably in the voice's own recitation of the line, counting from 0. */
    fun notChecked(words: List<String>, reference: List<HeardWord>): Set<Int> {
        val c = costs(keys(words), heardKeys(reference))
        return c.indices.filter { (c[it] ?: 1.0) > BAR }.toSet()
    }

    /**
     * Each word's mark, and the one tip for this try, in GitaVani's order: nothing heard; a skipped word, then a
     * slipped one, before the words a short take never reached; then a take that stopped short; then all right, which
     * needs at least one word checked and right.
     */
    fun score(words: List<String>, heard: List<HeardWord>, notChecked: Set<Int>): Score {
        val heardKeys = heardKeys(heard)
        val c = costs(keys(words), heardKeys)
        val marks = words.indices.map { k ->
            val cost = c[k]
            when {
                k in notChecked -> Mark.NotChecked
                cost == null -> Mark.Skipped
                cost <= BAR -> Mark.Right
                else -> Mark.Slipped
            }
        }
        val checked = marks.indices.filter { marks[it] != Mark.NotChecked }
        // The words a take that stopped short never reached: the last checked ones, all skipped.
        val tail = checked.takeLastWhile { marks[it] == Mark.Skipped }
        val skipped = checked.dropLast(tail.size).firstOrNull { marks[it] == Mark.Skipped }
        val slipped = checked.firstOrNull { marks[it] == Mark.Slipped }
        val tip = when {
            heardKeys.isEmpty() -> Tip.NothingHeard
            checked.isEmpty() -> Tip.CantCheck
            skipped != null -> Tip.Skipped(skipped)
            slipped != null -> Tip.Slipped(slipped)
            tail.size >= 2 && tail.size < checked.size -> Tip.EndedEarly
            tail.isNotEmpty() -> Tip.Skipped(tail.first())
            else -> Tip.AllRight
        }
        return Score(marks, tip)
    }

    /** A space between words. One before a vowel sign (a slip in a few source lines) doesn't split, as in Swift. */
    private val space = Regex(" (?!\\p{M})")

    /** The first letter of each Gurmukhi word, without its vowel signs, for the take from memory. */
    fun firstLetters(gurmukhi: String): String =
        gurmukhi.split(space).mapNotNull { word ->
            word.firstOrNull { it.code in 0x0A05..0x0A39 || it.code in 0x0A59..0x0A5E || it.code in 0x0A72..0x0A74 }
        }.joinToString(" ")
}
