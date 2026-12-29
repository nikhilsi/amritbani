package com.omspark.amritbani.logic

import com.omspark.amritbani.logic.DownloadProgress.Recording
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Settings, Downloads: what a row's line counts, and how often a wrong answer is tried again. iOS's DownloadProgressTests. */
class DownloadProgressTest {
    private val book = listOf(Recording(1, 100), Recording(2, 50), Recording(3, 50))

    @Test fun countsBytesStillArriving() {
        assertEquals(40, DownloadProgress.bytes(book, stored = emptySet(), received = mapOf(1 to 30L, 2 to 10L), shown = 0))
        assertEquals(80, DownloadProgress.bytes(book, stored = setOf(2), received = mapOf(1 to 30L), shown = 0))
    }

    /** A file on the phone counts once, in full, whatever its last report said. */
    @Test fun aFileOnThePhoneCountsOnce() {
        assertEquals(100, DownloadProgress.bytes(book, stored = setOf(1), received = mapOf(1 to 60L), shown = 0))
    }

    @Test fun neverPastAFilesSizeOrTheTotal() {
        assertEquals(50, DownloadProgress.bytes(book, stored = emptySet(), received = mapOf(2 to 90L), shown = 0))
        assertEquals(200, DownloadProgress.bytes(book, stored = setOf(1, 2, 3), received = emptyMap(), shown = 500))
    }

    /** A file that failed its check is fetched again: the line holds rather than going back. */
    @Test fun theLineNeverGoesBack() {
        assertEquals(120, DownloadProgress.bytes(book, stored = emptySet(), received = mapOf(1 to 10L), shown = 120))
    }

    /** Another row's recording isn't this row's. */
    @Test fun otherTracksDontCount() {
        assertEquals(0, DownloadProgress.bytes(book, stored = setOf(9), received = mapOf(8 to 40L), shown = 0))
    }

    @Test fun threeTriesInAll() {
        assertEquals(2, DownloadProgress.nextTry(1))
        assertEquals(3, DownloadProgress.nextTry(2))
        assertNull(DownloadProgress.nextTry(3))
    }
}
