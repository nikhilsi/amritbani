package com.omspark.amritbani.logic

import com.omspark.amritbani.data.BookAudio
import com.omspark.amritbani.data.TimingEntry
import java.io.File
import java.nio.file.Files
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

/**
 * Whole-book playback rules on a small book: two recordings, page 2 split between them, and page 3 starting a line early
 * because its first line is dark. iOS's BookLogicTests.
 */
class BookLogicTest {
    private fun book(key: String = "sggs-dgs", voiceId: Int = 101, a: Int = 50001, b: Int = 50002): BookAudio = fromJson("""
        {"key":"$key","source":"G","voice":"V","voice_id":$voiceId,
         "recordings":[
          {"track":$a,"file":"books/$key/$a.m4a","source":"archive.org","duration":600,"bytes":10,"first_line":0,"last_line":39,"pages":[1,2],"pass_rate":0.9},
          {"track":$b,"file":"books/$key/$b.m4a","source":"archive.org","duration":600,"bytes":10,"first_line":40,"last_line":79,"pages":[2,3],"pass_rate":0.8}],
         "page_starts":{"1":[$a,3.5,0],"2":[$a,300,0],"3":[$b,250,1]}}
        """)

    private val second = listOf(
        TimingEntry(1040, 1.0, 5.0, passed = true, row = 40),
        TimingEntry(1041, 5.0, 9.0, passed = false, row = 41),
        TimingEntry(1042, 9.0, 14.0, passed = true, row = 42),
    )

    @Test fun aPageStartsInTheRecordingThatHoldsIt() {
        val b = book()
        assertEquals(0, PlaybackLogic.startOfPage(1, b)?.index)
        assertEquals(PlaybackLogic.BookSpot(1, 250.0), PlaybackLogic.startOfPage(3, b))
        assertNull(PlaybackLogic.startOfPage(9, b))
    }

    @Test fun aSplitPageIsInBothRecordings() {
        val b = book()
        assertEquals(listOf(0, 1), PlaybackLogic.recordingsCovering(2, b))
        assertEquals(listOf(0), PlaybackLogic.recordingsCovering(1, b))
        assertEquals(1, PlaybackLogic.recordingHolding(40, b))
        assertNull(PlaybackLogic.recordingHolding(80, b))
    }

    @Test fun theSameVoiceResumesByTimeAnotherByRow() {
        val place = Place(50002, 7.5, lineId = 1041, row = 41)
        assertEquals(7.5, PlaybackLogic.resume(place, book()) { emptyList() }?.seconds)
        // Another voice: its recording that recites row 41, at the next row it times (41 is dark there).
        val other = book("sggs-sethi", 102, 70001, 70002)
        assertEquals(PlaybackLogic.BookSpot(1, 9.0), PlaybackLogic.resume(place, other) { if (it == 70002) second else emptyList() })
    }

    @Test fun aBookPlaceIsKeptPerBookNotPerVoice() {
        assertEquals("book.G", PlaybackLogic.bookKey("G"))
        assertEquals("sehaj.G", PlaybackLogic.sehajKey("G"))
        assertEquals("the Sehaj Paath keeps its own place", "sehaj.D", PlaybackLogic.sehajKeyOfBook("book.D"))
    }

    @Test fun aDarkLastLineStillHasAStart() {
        // A recording's last lines can be dark: a tap there plays from the line's own estimate, not nothing.
        val tail = listOf(TimingEntry(1, 0.0, 4.0, passed = true, row = 10), TimingEntry(2, 4.0, 9.0, passed = false, row = 11))
        assertEquals(4.0, PlaybackLogic.startTime(11, tail))
        assertEquals(0.0, PlaybackLogic.startTime(10, tail))
        assertNull(PlaybackLogic.startTime(12, tail))
    }

    @Test fun aRowNoRecordingHoldsGoesOnToTheNextRecording() {
        val gap = fromJson<BookAudio>("""
            {"key":"k","source":"G","voice":"V","voice_id":102,
             "recordings":[
              {"track":1,"file":"f1","source":"s","duration":60,"bytes":1,"first_line":0,"last_line":9,"pages":[1,1],"pass_rate":1},
              {"track":2,"file":"f2","source":"s","duration":60,"bytes":1,"first_line":12,"last_line":20,"pages":[2,2],"pass_rate":1}],
             "page_starts":{"1":[1,0,0],"2":[2,0,1],"3":[2,0,2]}}
            """)
        assertEquals("rows 10 and 11 are in no recording", 1, PlaybackLogic.recordingHolding(11, gap))
        val second = listOf(TimingEntry(5, 2.0, 6.0, passed = true, row = 12))
        val r = PlaybackLogic.resume(Place(99, 3.0, lineId = 4, row = 11), gap) { if (it == 2) second else emptyList() }
        assertEquals("at the next recording's first lit line", PlaybackLogic.BookSpot(1, 2.0), r)
        // A page with none of its own starts at the next page's start (flag 2).
        assertEquals(1, PlaybackLogic.startOfPage(3, gap)?.index)
    }
}

/**
 * The launch clean-up's list: every file the build can play, and nothing when a list can't be read. iOS's
 * ListedFilesTests.
 */
class ListedFilesTest {
    private val data = BuiltData.service

    @Test fun listsDailyAndBookFilesOnly() {
        val files = PlaybackLogic.listedFiles(data.audio, data::book)!!
        assertTrue("daily/1002.m4a" in files)
        assertTrue("books/sggs-dgs-128k/50001.m4a" in files)
        assertTrue(files.any { it.startsWith("books/sggs-sethi/") })
        assertFalse("the old 64 kbps copy isn't listed", "books/sggs-dgs/50001.m4a" in files)
    }

    @Test fun nothingWhenAListCantBeRead() {
        assertNull("a book", PlaybackLogic.listedFiles(data.audio) { key -> data.book(key).takeIf { key != "dasam-dgs" } })
        assertNull("audio.json", PlaybackLogic.listedFiles(null, data::book))
    }

    @Test fun nothingWhenBooksOrTracksAreMissing() {
        assertNull(PlaybackLogic.listedFiles(data.audio.copy(books = emptyList()), data::book))
        assertNull(PlaybackLogic.listedFiles(data.audio.copy(tracks = emptyList()), data::book))
    }
}

/** Which saved files the launch clean-up removes. iOS's UnlistedFilesTests. */
class UnlistedFilesTest {
    @get:Rule val folder = TemporaryFolder()

    @Test fun removesOnlyUnlistedRegularFiles() {
        val root = File(folder.root, "real/Audio")
        val listed = setOf("daily/1002.m4a", "books/sggs-dgs-128k/50001.m4a", "books/with space/1.m4a")
        for (path in listed + listOf("books/sggs-dgs/50001.m4a", "daily/9999.m4a", "stray.txt")) {
            File(root, path).apply { parentFile!!.mkdirs(); writeText("x") }
        }
        // Links inside, to a file, to a folder and to itself, are left alone and not followed.
        Files.createSymbolicLink(File(root, "link.m4a").toPath(), File(root, "daily/1002.m4a").toPath())
        Files.createSymbolicLink(File(root, "around").toPath(), root.toPath())

        val unlisted = setOf("books/sggs-dgs/50001.m4a", "daily/9999.m4a", "stray.txt")
        fun found(at: File) = PlaybackLogic.unlistedFiles(at, listed).map { it.path.removePrefix(root.canonicalPath + "/") }.toSet()
        assertEquals(unlisted, found(root))
        // The same through a link to its folder, as on an iPhone, and nothing for a folder that isn't there yet.
        val link = Files.createSymbolicLink(File(folder.root, "link").toPath(), File(folder.root, "real").toPath()).toFile()
        assertEquals(unlisted, found(File(link, "Audio")))
        assertTrue(PlaybackLogic.unlistedFiles(File(root, "nowhere"), listed).isEmpty())
    }
}
