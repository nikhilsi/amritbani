package com.omspark.amritbani.logic

import com.omspark.amritbani.data.DataService
import com.omspark.amritbani.data.Line
import com.omspark.amritbani.data.TrackTiming
import java.io.File
import kotlin.math.roundToInt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Every file the build puts in the app reads with the app's models, every bani resolves, and every timing points at its
 * own line. iOS's DataDecodeTests.
 */
class DataDecodeTest {
    private val data = BuiltData.service

    companion object {
        /** Every line of both books and the lines only a bani has, by ID, read through the app's models. */
        private val lines: Map<Int, Line> by lazy {
            val all = HashMap<Int, Line>()
            for ((source, count) in ReaderLogic.pageCount) {
                for (n in 1..count) BuiltData.service.page(source, n)!!.lines.associateByTo(all) { it.id }
            }
            fromJson<Map<String, Line>>(File(BuiltData.folder, "bani_only.json").readText()).values.associateByTo(all) { it.id }
            all
        }
    }

    @Test fun everyBundledFileDecodes() {
        val linesBySource = HashMap<String, Int>()
        val ids = mutableListOf<Int>()
        for ((source, count) in ReaderLogic.pageCount) {
            for (n in 1..count) {
                val page = data.page(source, n)!!
                assertEquals(source, page.source)
                assertEquals(n, page.page)
                assertFalse("$source $n has no lines", page.lines.isEmpty())
                linesBySource.merge(source, page.lines.size, Int::plus)
                for (line in page.lines) {
                    val place = data.index.locate(line.id)
                    assertTrue("line ${line.id} is on $source $n, the index says $place", place?.source == source && place.page == n)
                    ids.add(line.id)
                }
            }
        }
        assertEquals(data.version.lines, linesBySource)
        assertEquals("the index has every line once, sorted for its binary search", ids.sorted(), data.index.ids.toList())
        assertEquals(ids.size, ids.toSet().size)
        assertFalse(data.charset().isEmpty())

        assertEquals(data.library.banis.size, File(BuiltData.folder, "banis").listFiles()!!.count { it.extension == "json" })
        for (summary in data.library.banis) {
            assertNotNull("bani ${summary.id}", data.bani(summary.id))
            assertNotNull("bani ${summary.id} has no English name", summary.e)
        }
    }

    /** Every line of every bani, at all four lengths, resolves to a full line through the reader's own functions. */
    @Test fun everyBaniResolvesAtEveryLength() {
        for (summary in data.library.banis) {
            val bani = data.bani(summary.id)!!
            for (length in 0 until 4) {
                val shown = ReaderLogic.lines(bani.lines, length)
                assertFalse("bani ${summary.id} has no lines at length $length", shown.isEmpty())
                val items = ReaderLogic.items(bani.lines, length, data::line)
                assertEquals("bani ${summary.id} at length $length has lines that don't resolve", shown.size, items.size)
                assertTrue("bani ${summary.id} has an empty line", items.none { it.line.g.isEmpty() })
                assertEquals(shown.map { it.id }, items.map { it.line.id })
            }
        }
    }

    /** The daily banis show their pause marks and their pauri breaks. */
    @Test fun dailyBanisHavePauseMarksAndVerseBreaks() {
        for ((id, minBreaks) in listOf(2 to 38, 4 to 40, 6 to 10, 9 to 25, 10 to 40)) {
            val items = ReaderLogic.items(ReaderLogic.lines(data.bani(id)!!.lines, 0), resolve = data::line)
            // Every line BaniDB marks must show its pauses (Jaap Sahib marks 71 of its 808 lines).
            val marked = items.count { !it.line.v.isNullOrEmpty() }
            val paused = items.count { item -> ReaderLogic.words(item.line.g, item.line.v).any { it.pause != null } }
            assertTrue("bani $id has no pause data", marked > 0)
            assertEquals("bani $id: $marked lines have pause data but only $paused show it", marked, paused)
            assertTrue("bani $id runs its verses together", items.count { it.shabadBreak } >= minBreaks)
        }
    }

    /** Seven lines have a space before a vowel sign, where a plain split would make a word more than Swift does. */
    @Test fun sevenLinesSplitDifferentlyThanAtEverySpace() {
        val different = lines.values.sumOf { l ->
            listOf(l.g, l.r, l.h).count { s -> ReaderLogic.splitWords(s) != s.split(' ').filter { it.isNotEmpty() } }
        }
        assertEquals(7, different)
    }

    /** The track list and every timing file decode, and every timed line is a line of its bani. */
    @Test fun recordingsAndTimingsDecode() {
        val catalog = data.audio
        assertEquals("https://audio.amritbani.app/", catalog.baseUrl)
        assertFalse(catalog.tracks.isEmpty())
        for (track in catalog.tracks.filter { it.isTimed }) {         // an untimed recording has no timing file
            val entries = data.timing(track.track)
            assertFalse("track ${track.track} has no timings", entries.isEmpty())
            val raw = fromJson<TrackTiming>(File(BuiltData.folder, "timings/${track.track}.json").readText())
            assertEquals("track ${track.track} has a malformed entry", raw.lines.size, entries.size)
            assertTrue("track ${track.track} is out of time order", entries.zipWithNext().all { (a, b) -> a.start <= b.start })
            val bani = data.bani(track.bani)!!
            // Each row points at its own line in the bani (a bani can hold a line twice).
            assertTrue("track ${track.track} has a row that isn't its line", entries.all { bani.lines.getOrNull(it.row)?.id == it.lineId })
            // A reciter may go back a line or two to repeat; a long jump back means the mapping broke.
            val jump = entries.filter { it.passed }.zipWithNext().firstOrNull { (a, b) -> b.row < a.row - 3 }
            assertNull("track ${track.track} jumps back from row ${jump?.first?.row} to ${jump?.second?.row}", jump)
        }
        // Bhai Jarnail Singh's Rehras (1021) around 952 s, where Khalis skips a position.
        val rehras = data.timing(1021)
        for ((lineId, near) in listOf(87307 to 951.6, 87308 to 953.1, 87309 to 956.6)) {
            assertEquals("Rehras line $lineId", near, rehras.first { it.lineId == lineId }.let { (it.start * 10).roundToInt() / 10.0 }, 1e-9)
        }
        assertNull("an Anand Sahib line lit inside the Savaiya", rehras.firstOrNull { it.lineId == 39134 && it.start < 1000 })
        // Japji Sahib in the default voice, the first milestone.
        assertEquals(PlaybackLogic.DEFAULT_VOICE_ID, PlaybackLogic.track(2, "sgpc", null, catalog.tracks)?.track?.voiceId)
    }

    /**
     * Each whole book's timings run in time order, and every row is that line's place in the book, counting only the
     * lines with Gurmukhi, as the reader shows them.
     */
    @Test fun bookRowsPointAtTheirOwnLines() {
        val order = ReaderLogic.pageCount.mapValues { (source, count) ->
            (1..count).flatMap { n -> ReaderLogic.items(data.page(source, n)!!.lines).map { it.line.id } }
        }
        for (summary in data.audio.books) {
            val book = data.book(summary.key)!!
            assertEquals(summary.recordings, book.recordings.size)
            for (r in book.recordings) {
                val entries = data.timing(r.track)
                assertTrue("track ${r.track} is out of time order", entries.zipWithNext().all { (a, b) -> a.start <= b.start })
                assertTrue("track ${r.track} has a row that isn't its line", entries.all { order.getValue(book.source).getOrNull(it.row) == it.lineId })
            }
            for (page in 1..ReaderLogic.pageCount.getValue(book.source)) {
                assertNotNull("${summary.key} page $page starts nowhere", PlaybackLogic.startOfPage(page, book))
            }
        }
    }

    /** Every word time has its spoken word in both scripts, and the times run in order inside the line. */
    @Test fun wordTimesMatchTheWords() {
        val tracks = data.audio.tracks.filter { it.isTimed }.map { it.track } +
            data.audio.books.flatMap { b -> data.book(b.key)!!.recordings.map { it.track } }
        // The spoken words of a line are counted once, not once for each recording of it.
        val counts = HashMap<Int, Pair<Int, Int>>()
        fun counts(id: Int) = counts.getOrPut(id) {
            val line = lines.getValue(id)
            fun spoken(s: String, script: ReaderLogic.Script) = ReaderLogic.spokenWordIndices(ReaderLogic.splitWords(s), script).size
            spoken(line.g, ReaderLogic.Script.GURMUKHI) to spoken(line.r, ReaderLogic.Script.ROMAN)
        }
        var lit = 0
        var worded = 0
        for (track in tracks) {
            for (e in data.timing(track).filter { it.passed }) {
                lit++
                if (e.wordStarts.isEmpty()) continue
                worded++
                val (gurmukhi, roman) = counts(e.lineId)
                assertEquals("track $track line ${e.lineId}: word times don't match its spoken Gurmukhi words", gurmukhi, e.wordStarts.size)
                assertEquals("track $track line ${e.lineId}: word times don't match its Roman words", roman, e.wordStarts.size)
                // Each word lit at least a tick of the app's 0.1 s clock, the last before the line ends.
                assertTrue("track $track line ${e.lineId}: a word lit under 0.1 s: ${e.wordStarts}",
                    (e.wordStarts + e.end).zipWithNext().all { (a, b) -> b - a >= 0.099 })
            }
        }
        assertTrue("most lit lines have word times", worded.toDouble() / maxOf(lit, 1) > 0.85)
    }

    /** Four banis vary by tradition length, and Buddha Dal is the longest in each. */
    @Test fun fourBanisVaryByLength() {
        val varying = data.library.banis.map { it.id }.filter { ReaderLogic.lengthVaries(data.bani(it)!!.lines) }
        for (id in varying) {
            val counts = (0 until 4).map { ReaderLogic.lines(data.bani(id)!!.lines, it).size }
            assertEquals("bani $id: Buddha Dal should be the longest, got $counts", counts.max(), counts[3])
        }
        assertEquals("Chaupai Sahib, Rehras Sahib, Aarti and Kirtan Sohila", listOf(9, 21, 22, 23), varying.sorted())
    }

    /** What was used longest ago leaves memory first, and is read again when it's asked for. */
    @Test fun pagesReadAgainAfterTheyLeaveMemory() {
        var reads = 0
        val service = DataService { reads++; File(BuiltData.folder, it).inputStream() }
        for (n in 1..60) service.page("G", n)
        assertEquals(60, reads)
        service.page("G", 1)
        assertEquals("kept", 60, reads)
        service.page("G", 61)                 // ang 2 is now the one used longest ago
        service.page("G", 1)
        assertEquals(61, reads)
        assertEquals(2, service.page("G", 2)?.page)
        assertEquals("read again", 62, reads)
        assertNull("not in the book", service.page("G", 1431))
    }

    /** A shabad's lines are next to each other in both books, and one that runs over its page is found whole from any line. */
    @Test fun aShabadIsWholeAcrossItsPages() {
        for ((source, last) in ReaderLogic.pageCount) {
            val lines = (1..last).flatMap { p -> data.page(source, p)!!.lines.map { p to it } }.filter { (_, line) -> line.g.isNotEmpty() && line.s != null }
            val shabads = lines.groupBy { (_, line) -> line.s!! }
            assertEquals("$source: one stretch each", shabads.size, lines.zipWithNext().count { (a, b) -> a.second.s != b.second.s } + 1)
            val runOver = shabads.filterValues { it.first().first != it.last().first }
            assertTrue("$source: ${runOver.size} run over", runOver.size > 300)
            for ((number, all) in runOver) {
                val ids = all.map { it.second.id }
                for (id in listOf(ids.first(), ids.last())) {
                    val shabad = data.shabad(id)!!
                    assertEquals(source to number, shabad.source to shabad.number)
                    assertEquals(ids, shabad.lines.map { it.id })
                }
            }
        }
        assertNull("a line only a bani has", data.shabad(DataService.BANI_ONLY_BASE + 1))
    }
}
