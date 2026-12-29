package com.omspark.amritbani.logic

import com.omspark.amritbani.data.AudioCatalog
import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.data.BookAudio
import com.omspark.amritbani.data.TimingEntry
import java.io.File
import java.nio.file.Files
import java.nio.file.LinkOption
import kotlinx.serialization.Serializable

/**
 * The player's rules in plain Kotlin, ported from iOS's PlaybackLogic.swift, so the unit tests can run them. The player
 * calls these. Change them together with the Swift.
 */
object PlaybackLogic {
    /**
     * Every recording file this build can play, relative to the audio folder: audio.json's tracks and each book's
     * recordings. `book` reads a book by its key. Null when any of them can't be read, so the launch clean-up never
     * removes a listener's downloads over a read error. Null too when audio.json lists no tracks or no books: a data
     * build that lost them mustn't delete every downloaded book.
     */
    fun listedFiles(catalog: AudioCatalog?, book: (String) -> BookAudio?): Set<String>? {
        if (catalog == null || catalog.tracks.isEmpty() || catalog.books.isEmpty()) return null
        val files = catalog.tracks.mapTo(HashSet()) { it.file }
        for (summary in catalog.books) {
            val b = book(summary.key) ?: return null
            b.recordings.mapTo(files) { it.file }
        }
        return files
    }

    /**
     * The saved files under `root` that `listed` doesn't name: what the launch clean-up removes. Links in the path to
     * `root` are resolved first, and links inside it are never followed or returned, so only regular files are.
     */
    fun unlistedFiles(root: File, listed: Set<String>): List<File> {
        val base = root.canonicalFile
        return base.walkTopDown()
            .onEnter { !Files.isSymbolicLink(it.toPath()) }
            .filter { Files.isRegularFile(it.toPath(), LinkOption.NOFOLLOW_LINKS) }
            .filter { it.path.removePrefix(base.path + "/") !in listed }
            .toList()
    }

    /** The speeds offered. */
    val speeds = listOf(0.25f, 0.5f, 0.75f, 1f, 1.25f, 1.5f, 2f)

    /** The voice the daily banis start with: Bhai Rajinderpal Singh, Khalis artist 10. */
    const val DEFAULT_VOICE_ID = 10

    // The current line

    /**
     * The entry playing at `time`: the last one starting at or before it. Entries are back to back, so a short silence
     * between lines keeps the line before lit. Null before the first line starts.
     */
    fun entryIndex(time: Double, entries: List<TimingEntry>): Int? = lastAtOrBefore(time, entries.size) { entries[it].start }

    /** The bani row to light at `time`, or null when the entry there failed its check. */
    fun litRow(time: Double, entries: List<TimingEntry>): Int? =
        entryIndex(time, entries)?.let { entries[it] }?.takeIf { it.passed }?.row

    /**
     * The word being recited in an entry: the last spoken word whose start has passed, counting from 0. Null when the
     * entry isn't lit or has no word times, so it lights as a whole line.
     */
    fun wordIndex(time: Double, entry: TimingEntry): Int? {
        if (!entry.passed || entry.wordStarts.isEmpty()) return null
        return lastAtOrBefore(time, entry.wordStarts.size) { entry.wordStarts[it] } ?: 0
    }

    /** The last of `count` rising starts that is at or before `time`, by binary search. */
    private inline fun lastAtOrBefore(time: Double, count: Int, start: (Int) -> Double): Int? {
        var low = 0
        var high = count - 1
        var found: Int? = null
        while (low <= high) {
            val mid = (low + high) / 2
            if (start(mid) <= time) {
                found = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return found
    }

    /**
     * Where a row starts in a recording, or else the next row in the bani that the recording times (a row whose timing
     * failed, or one this length doesn't recite). Rows count every length, so a place from another length still finds
     * its spot.
     */
    fun startTime(row: Int, entries: List<TimingEntry>): Double? {
        var best: TimingEntry? = null
        for (e in entries) {
            if (!e.passed || e.row < row) continue
            if (best == null || e.row < best.row || (e.row == best.row && e.start < best.start)) best = e
        }
        // No lit row from here on (a recording's dark last lines): the row's own dark entry, a spread-out estimate,
        // rather than nothing.
        return (best ?: entries.firstOrNull { it.row == row })?.start
    }

    // Previous and Next

    /**
     * Where Next goes: the start of the next lit row after the one playing at `time`. Null at the last line, so a set
     * can step to its next bani.
     */
    fun nextLineStart(time: Double, entries: List<TimingEntry>): Double? {
        val current = entryIndex(time, entries) ?: -1
        return (current + 1 until entries.size).firstOrNull { entries[it].passed && entries[it].start > time }
            ?.let { entries[it].start }
    }

    /**
     * Where Previous goes: the start of the line playing, when more than `grace` seconds have gone by (the way a music
     * player restarts a song), else the start of the lit line before it. Null before the first line, so a set can step
     * to its previous bani.
     */
    fun previousLineStart(time: Double, entries: List<TimingEntry>, grace: Double = 2.0): Double? {
        val current = entryIndex(time, entries) ?: return null
        if (entries[current].passed && time - entries[current].start > grace) return entries[current].start
        return (0 until current).lastOrNull { entries[it].passed }?.let { entries[it].start }
    }

    // Sets

    /**
     * A set's playlist: each bani's recording at the length, in the set's order, with each bani's chosen voice
     * (`voices`, by bani) and the fallback rule. Banis with no recording at that length are left out.
     */
    fun playlist(banis: List<Int>, length: String, voices: Map<Int, Int>, tracks: List<AudioTrack>): List<AudioTrack> =
        banis.mapNotNull { track(it, length, voices[it], tracks)?.track }

    // Choosing a recording

    /** The voices that recite a bani at a length, in order, for the voice picker. */
    fun voices(bani: Int, length: String, tracks: List<AudioTrack>): List<AudioTrack> =
        tracks.filter { it.bani == bani && length in it.lengths }.sortedBy { it.voiceId }

    /**
     * A recording picked for a bani. `fellBack` says the voice wanted (the chosen one, or the default when none was
     * chosen) recites this bani but not at this length, so the screen can say which voice is playing.
     */
    data class Pick(val track: AudioTrack, val fellBack: Boolean)

    /**
     * The recording to play for a bani at a length: the chosen voice when it recites that length, else the default
     * voice, else the first voice that does. Null when no recording has that length.
     */
    fun track(bani: Int, length: String, preferredVoice: Int?, tracks: List<AudioTrack>): Pick? {
        val candidates = voices(bani, length, tracks)
        if (candidates.isEmpty()) return null
        candidates.firstOrNull { it.voiceId == preferredVoice }?.let { return Pick(it, fellBack = false) }
        val pick = candidates.firstOrNull { it.voiceId == DEFAULT_VOICE_ID } ?: candidates[0]
        val wanted = preferredVoice ?: DEFAULT_VOICE_ID
        return Pick(pick, pick.voiceId != wanted && tracks.any { it.bani == bani && it.voiceId == wanted })
    }

    /** Where a set goes on: its place in the playlist, and whether to resume inside it rather than from its top. */
    data class ContinueAt(val index: Int, val fromPlace: Boolean)

    /**
     * Where a set's Continue picks up: the saved bani, or, when it has no recording at the length now chosen, the next
     * bani in the set that has one. Null when nothing after it has a recording.
     */
    fun continueIndex(savedBani: Int, setBanis: List<Int>, playlistBanis: List<Int>): ContinueAt? {
        val i = playlistBanis.indexOf(savedBani)
        if (i >= 0) return ContinueAt(i, fromPlace = true)
        val position = setBanis.indexOf(savedBani)
        if (position < 0) return null
        val later = setBanis.drop(position + 1).toSet()
        val next = playlistBanis.indexOfFirst { it in later }
        return if (next < 0) null else ContinueAt(next, fromPlace = false)
    }

    // Whole books

    /** The voice the whole books start with: Master Darshan Singh Ji. */
    const val DEFAULT_BOOK_VOICE_ID = 101

    /** The place key for a book: one place per book, whatever the voice. */
    fun bookKey(source: String): String = "book.$source"

    /**
     * The Sehaj Paath's own place in a book: kept apart from the book's place, so looking up a shabad doesn't move it.
     * From a source ("G"), or a book key ("book.G").
     */
    fun sehajKey(source: String): String = "sehaj.$source"
    fun sehajKeyOfBook(bookKey: String): String = sehajKey(bookKey.drop("book.".length))

    /** A spot in a book: the recording (its place in the book's list) and the seconds into it. */
    data class BookSpot(val index: Int, val seconds: Double)

    /** Where a page starts. */
    fun startOfPage(page: Int, book: BookAudio): BookSpot? {
        val v = book.pageStarts[page.toString()]?.takeIf { it.size >= 2 } ?: return null
        val i = book.recordings.indexOfFirst { it.track == v[0].toInt() }
        return if (i < 0) null else BookSpot(i, v[1])
    }

    /** The recordings that recite some of a page, in order: those whose pages cover it. */
    fun recordingsCovering(page: Int, book: BookAudio): List<Int> = book.recordings.indices.filter { i ->
        val p = book.recordings[i].pages
        p != null && p.size == 2 && page in p[0]..p[1]
    }

    /**
     * The recording that recites a row of the book (its place in the line order), or, for a row no recording holds, the
     * first one after it.
     */
    fun recordingHolding(row: Int, book: BookAudio): Int? {
        val holds = book.recordings.indexOfFirst { it.firstLine != null && row in it.firstLine..it.lastLine }
        if (holds >= 0) return holds
        return book.recordings.indexOfFirst { it.firstLine != null && it.firstLine > row }.takeIf { it >= 0 }
    }

    /**
     * Where a saved book place picks up in this voice: the same recording by time, else the recording that recites the
     * saved row, at that row or the next one it times. `entries` gives a recording's timings by track.
     */
    fun resume(place: Place, book: BookAudio, entries: (Int) -> List<TimingEntry>): BookSpot? {
        val same = book.recordings.indexOfFirst { it.track == place.track }
        if (same >= 0) return BookSpot(same, place.seconds)
        val row = place.row ?: return null
        val i = recordingHolding(row, book) ?: return null
        return BookSpot(i, startTime(row, entries(book.recordings[i].track)) ?: 0.0)
    }

    // Places

    /**
     * Where to start after a saved place. The same recording resumes by time. A different one (another voice or length)
     * resumes at the saved row, or the next row it times.
     */
    fun resumeTime(place: Place, track: Int, entries: List<TimingEntry>): Double {
        if (place.track == track) return place.seconds
        val row = place.row ?: return 0.0
        return startTime(row, entries) ?: 0.0
    }

    /**
     * The row "Continue from" names, among the rows on screen (in order): the saved row, or, when this length doesn't
     * show it, the next one that does, which is where the player goes on too. Null past the last.
     */
    fun continueRow(saved: Int, shown: List<Int>): Int? = shown.firstOrNull { it >= saved }
}

/**
 * The word being recited, and how many word times its entry has: the line checks that count against its own spoken words
 * before lighting one, so timings that don't fit the text light nothing.
 */
data class LitWord(val index: Int, val count: Int)

/**
 * A saved place in a bani or book: the recording, the seconds into it, and the line playing with its row in the bani.
 * Saved as JSON under the iPhone's names.
 */
@Serializable
data class Place(val track: Int, val seconds: Double, val lineId: Int? = null, val row: Int? = null)

/** A saved place in a set or a book's playlist: which item, its bani (0 for a book), and the place in it. */
@Serializable
data class SetPlace(val index: Int, val baniId: Int, val place: Place)
