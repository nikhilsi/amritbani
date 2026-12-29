package com.omspark.amritbani.logic

/**
 * The rules behind Settings, Downloads in plain Kotlin, ported from iOS's DownloadProgress.swift, so the unit tests can
 * run them. Few of a voice's or a book's recordings finish until near the end, so counting only finished files would
 * hold the line still for minutes.
 */
object DownloadProgress {
    /** A recording in a row, and its size. */
    data class Recording(val track: Int, val bytes: Long)

    /**
     * What a row shows: the bytes of its recordings on the phone, and the bytes received so far of those still
     * downloading. Each recording counts once: from the phone when it's there, else what has been received, up to its
     * size. Never less than `shown`, what the row showed last in this download, so the line doesn't go back when a file
     * fails its check, and never more than the row's total.
     */
    fun bytes(recordings: List<Recording>, stored: Set<Int>, received: Map<Int, Long>, shown: Long): Long {
        val total = recordings.sumOf { it.bytes }
        val count = recordings.sumOf { if (it.track in stored) it.bytes else minOf(it.bytes, received[it.track] ?: 0) }
        return minOf(total, maxOf(shown, count))
    }

    /** The number of the next try after `tries` that came back wrong, or null to give up. */
    fun nextTry(tries: Int): Int? = (tries + 1).takeIf { it <= MAX_TRIES }

    /**
     * The most tries a recording gets before the download gives up on it. The system retries a lost connection by
     * itself; this is for an answer that isn't the whole file.
     */
    const val MAX_TRIES = 3
}
