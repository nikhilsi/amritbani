package com.omspark.amritbani

import android.app.DownloadManager
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.performClick
import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.speech.KirtanModelStore
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/** Settings, Downloads, with Android's own download service and a small voice (one bani, 14 MB). */
class DownloadsTest : WalkThrough() {
    private val downloads get() = app.downloads
    /** Bhai Manjit Singh Bedi: one bani. */
    private val small: List<AudioTrack> by lazy { app.data.audio.tracks.groupBy { it.voiceId }.values.filter { it.size == 1 }.minBy { it[0].bytes } }
    private val baseUrl get() = app.data.audio.baseUrl

    /** Nothing left from an earlier run, a whole book included. */
    @Before fun removeFirst() = onMain {
        downloads.stopAll(downloads.queued.map { small[0].copy(track = it) })
        downloads.removeAll(small)
    }

    private fun records(): Int = app.getSystemService(DownloadManager::class.java).query(DownloadManager.Query()).use { it.count }

    @Test fun aVoiceDownloadsAndIsPutInItsPlace() {
        open("downloads")
        button("Download, ${small[0].voice}").performClick()
        // On a fast connection it may be here before anyone can look.
        compose.waitUntil(15_000) { onMain { small[0].track in downloads.queued || downloads.localFile(small[0]) != null } }
        waitFor("it's here", 60) { downloads.localFile(small[0]) != null && downloads.queued.isEmpty() }
        text("On this phone").assertExists()
        assertEquals("Android has no record of it left to clean up", 0, records())
        assertTrue("nothing left half done", File(app.getExternalFilesDir(null), "Incoming").listFiles().orEmpty().isEmpty())
        button("Remove, ${small[0].voice}").performClick()
        compose.onNode(hasText("Remove") and hasAnyAncestor(isDialog())).performClick()
        waitFor("it's gone") { downloads.localFile(small[0]) == null }
        button("Download, ${small[0].voice}").assertExists()
    }

    @Test fun stopLeavesNothingBehind() {
        onMain { downloads.downloadAll(small, baseUrl) }
        assertEquals(1, records())
        onMain { downloads.stopAll(small) }
        Thread.sleep(1500)
        assertEquals(0, records())
        assertTrue(onMain { downloads.queued.isEmpty() && downloads.failed.isEmpty() && downloads.localFile(small[0]) == null })
    }

    /** A book: only a few files are handed to Android at once, and Stop is quick. */
    @Test fun aWholeBookIsHandedOverAFewAtATime() {
        val book = app.data.book("sggs-sethi")!!
        val tracks = book.recordings.map { AudioTrack(book, it) }
        onMain { downloads.downloadAll(tracks, baseUrl) }
        assertTrue("${records()} at once", records() in 1..6)
        waitFor("some land and more are handed over", 60) { tracks.count { downloads.localFile(it) != null } >= 8 }
        assertTrue(records() in 1..6)
        onMain { downloads.removeAll(tracks) }
        assertEquals(0, records())
        assertTrue(onMain { downloads.queued.isEmpty() && tracks.none { downloads.localFile(it) != null } })
    }

    /** Cancel in Android's own notification stops them all. */
    @Test fun cancelInTheNotificationIsStop() {
        val book = app.data.book("sggs-sethi")!!
        val tracks = book.recordings.map { AudioTrack(book, it) }
        onMain {
            downloads.downloadAll(tracks, baseUrl)
            val manager = app.getSystemService(DownloadManager::class.java)
            val ids = manager.query(DownloadManager.Query()).use { c -> generateSequence { if (c.moveToNext()) c.getLong(c.getColumnIndexOrThrow(DownloadManager.COLUMN_ID)) else null }.toList() }
            manager.remove(*ids.toLongArray())
        }
        waitFor("they stop") { downloads.queued.isEmpty() }
        assertEquals(0, records())
        onMain { downloads.removeAll(tracks) }
    }

    /** A file the server doesn't have: three tries, then the row says so, and Download asks again. */
    @Test fun aFileThatNeverComesIsToldAfterThreeTries() {
        val missing = small.map { it.copy(file = "daily/none-such.m4a") }
        onMain { downloads.downloadAll(missing, baseUrl) }
        waitFor("it gives up", 40) { missing[0].track in downloads.failed }
        assertTrue(onMain { downloads.queued.isEmpty() })
        assertEquals(0, records())
        open("downloads")
        text("1 recording didn't download", substring = true).assertExists()
    }

    /** What plays is kept, and a recording removed while it plays doesn't come back by itself. */
    @Test fun whatPlaysIsKeptUnlessItWasRemoved() {
        val track = onMain { app.recordings.forBani(4)!!.track }
        onMain { downloads.removeAll(listOf(track)) }
        open("bani:4")
        tapPlay()
        waitFor("it's kept", 60) { downloads.localFile(track) != null }
        onMain { downloads.removeAll(listOf(track)); playback.pause(); playback.play() }
        Thread.sleep(2000)
        assertFalse(onMain { downloads.isFetching(track) })
        assertNull(onMain { downloads.localFile(track) })
    }

    @Test fun aFileThisVersionDoesntListIsCleanedUp() {
        val stray = File(app.getExternalFilesDir(null), "Audio/daily/9999.m4a").apply { parentFile!!.mkdirs(); writeText("old") }
        onMain { downloads.atLaunch(PlaybackLogic.listedFiles(app.data.audio, app.data::book)!! + KirtanModelStore.FILE.file) }
        waitFor("it's gone") { !stray.exists() }
    }
}
