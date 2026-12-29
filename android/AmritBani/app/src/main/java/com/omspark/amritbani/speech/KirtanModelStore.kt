package com.omspark.amritbani.speech

import android.text.format.Formatter
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.data.AudioTrack
import java.io.File
import java.io.IOException
import java.security.MessageDigest
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * The kirtan speech model on the phone: Find by listening, Learn and family voices share it. It never downloads by
 * itself. Once asked for, it comes the way a voice does (Downloads), on Wi-Fi, and its checksum is checked before the
 * first use. As iOS's KirtanModelStore.swift.
 */
class KirtanModelStore(private val app: AmritBaniApp) {
    sealed interface State {
        data object Absent : State
        /** The share of it here, 0 to 1. */
        data class Downloading(val share: Float, val waitingForWiFi: Boolean) : State
        data object Ready : State
        data object Failed : State
    }

    /** Where XNNPACK keeps the weights it has rearranged, so they aren't rearranged for every use. */
    private val weights = File(app.noBackupFilesDir, "kirtan-weights.bin")
    private val prefs = app.settings.prefs

    /** Main thread only. Screens that show it call Downloads.watch() while it downloads. */
    val state: State get() {
        val downloads = app.downloads
        downloads.changes                       // read, so a screen redraws when it lands
        return when {
            downloads.localFile(FILE) != null -> State.Ready
            FILE.track in downloads.queued -> {
                downloads.progressTick
                State.Downloading(downloads.bytesShown(listOf(FILE), ROW).toFloat() / FILE.bytes, !downloads.onWiFi)
            }
            FILE.track in downloads.failed -> State.Failed
            else -> State.Absent
        }
    }

    fun download() {
        app.downloads.forgetShown(ROW)
        app.downloads.downloadAll(listOf(FILE), app.data.audio.baseUrl)
    }

    fun stop() = app.downloads.stopAll(listOf(FILE))

    fun remove() {
        app.downloads.removeAll(listOf(FILE))
        weights.delete()
        prefs.edit().remove(CHECKED).apply()
    }

    /** What to say when the phone can't take it and keep 300 MB free, or null when there's room. */
    fun shortOfSpace(device: String): String? {
        val room = app.downloads.freeBytes - app.downloads.queuedBytes - SPARE
        if (room >= SPACE) return null
        fun size(bytes: Long) = Formatter.formatShortFileSize(app, bytes)
        return app.strings.text("Find by listening needs %@. There's room for %@, leaving 300 MB free for the %@.", size(SPACE), size(maxOf(0, room)), device)
    }

    /**
     * Opens the model, off the main thread. It takes about 400 MB while it's open: close it when done. One that's
     * damaged is removed, so the next try downloads it again.
     */
    suspend fun open(): KirtanModel {
        val file = withContext(Dispatchers.Main) { app.downloads.localFile(FILE) } ?: throw IOException("No model")
        try {
            if (prefs.getString(CHECKED, null) != SHA256) {
                if (sha256(file) != SHA256) throw IOException("The model's checksum is wrong")
                prefs.edit().putString(CHECKED, SHA256).apply()
            }
            return KirtanModel(file, weights, app.assets.open("kirtan-vocab.json"))
        } catch (e: Exception) {
            withContext(Dispatchers.Main) { remove() }
            throw e
        }
    }

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { from ->
            val buffer = ByteArray(1 shl 20)
            while (true) {
                val n = from.read(buffer)
                if (n < 0) break
                digest.update(buffer, 0, n)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    companion object {
        /** The model as Downloads takes it: a file on the server, with its size. */
        val FILE = AudioTrack(track = 800_001, bani = 0, voice = "", voiceId = 0, lengths = emptyList(),
            file = "models/kirtan-android-v1/kirtan-int8.tflite", bytes = 0, source = "", passRate = 0.0)
        const val SHA256 = ""
        /** What it takes on the phone, with the copy of its weights. */
        val SPACE: Long get() = FILE.bytes * 2
        const val SPARE = 300_000_000L
        const val ROW = "model"
        private const val CHECKED = "model.checked"
    }
}
