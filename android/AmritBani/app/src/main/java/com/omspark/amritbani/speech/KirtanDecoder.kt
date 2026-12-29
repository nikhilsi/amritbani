package com.omspark.amritbani.speech

/** A Gurmukhi word the kirtan model heard, and when it starts and ends, in seconds. */
data class HeardWord(val text: String, val start: Double, val end: Double)

/**
 * Turns the kirtan model's output into Gurmukhi words, ported from iOS's KirtanDecoder.swift. The model scores 256
 * letter pieces plus a blank every 40 ms or so. Greedy CTC: take the best piece per frame, drop a piece that repeats
 * the frame before and drop the blank, then join the pieces into words. A piece starting with "▁" starts a new word.
 */
object KirtanDecoder {
    private const val WORD_START = '\u2581'

    /**
     * Words from the best piece of each frame. `best` holds one piece number per frame, `blank` is the blank's number,
     * `seconds` the audio's length, which the frames share evenly.
     */
    fun words(best: IntArray, blank: Int, vocab: List<String>, seconds: Double): List<HeardWord> {
        val frames = best.size
        val frameSec = if (frames > 0) seconds / frames else 0.04
        val out = mutableListOf<HeardWord>()
        var cur = ""
        var start: Double? = null
        var prev = -1
        for ((t, v) in best.withIndex()) {
            if (v != prev && v != blank && v < vocab.size) {
                val piece = vocab[v]
                if (piece.startsWith(WORD_START)) {
                    if (cur.isNotEmpty()) out += HeardWord(cur, start ?: 0.0, t * frameSec)
                    cur = piece.drop(1)
                    start = t * frameSec
                } else {
                    if (start == null) start = t * frameSec
                    cur += piece
                }
            }
            prev = v
        }
        if (cur.isNotEmpty()) out += HeardWord(cur, start ?: 0.0, frames * frameSec)
        return out
    }
}
