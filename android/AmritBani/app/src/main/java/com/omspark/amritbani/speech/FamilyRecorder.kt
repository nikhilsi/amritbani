package com.omspark.amritbani.speech

import android.media.MediaRecorder
import android.os.Build
import android.os.SystemClock
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import com.omspark.amritbani.AmritBaniApp
import java.io.File
import java.util.UUID
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Records a family member reciting a bani, as AAC, mono, 64 kbps, with Start, Pause and Finish, as iOS's
 * FamilyRecorder.swift. A call or leaving the app pauses it, and it goes on only with Resume, so nothing is recorded
 * that wasn't meant to be.
 */
class FamilyRecorder(private val app: AmritBaniApp) {
    enum class Phase { IDLE, RECORDING, PAUSED, FAILED }

    var phase by mutableStateOf(Phase.IDLE); private set
    /** Seconds recorded so far. */
    var elapsed by mutableDoubleStateOf(0.0); private set
    val isGoing get() = phase == Phase.RECORDING || phase == Phase.PAUSED

    private var recorder: MediaRecorder? = null
    private var file: File? = null
    private var ticker: Job? = null
    private var watch: Job? = null
    private val focus = SoundFocus(app) { pause() }
    /** The recording's clock: what was recorded before the last pause, and when it last started. */
    private var before = 0L
    private var since = 0L

    fun start() {
        if (isGoing) return
        app.playback.pause()
        app.playback.keepPlace()        // Play from headphones mustn't move a finished set's screen under the recording
        val target = File(app.cacheDir, "recording-${UUID.randomUUID()}.m4a")
        val r = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(app) else @Suppress("DEPRECATION") MediaRecorder()
        try {
            if (!focus.take()) throw IllegalStateException("The sound is in use")
            r.setAudioSource(MediaRecorder.AudioSource.MIC)
            r.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            r.setAudioSamplingRate(AudioFiles.RATE)
            r.setAudioChannels(1)
            r.setAudioEncodingBitRate(AudioFiles.BITS)
            r.setOutputFile(target.path)
            r.setOnErrorListener { _, what, extra -> Log.w(TAG, "Recording error $what $extra"); pause() }
            r.prepare()
            r.start()
        } catch (e: Exception) {
            Log.w(TAG, "Recording didn't start", e)
            r.release()
            target.delete()
            focus.giveBack()
            phase = Phase.FAILED
            return
        }
        recorder = r
        file = target
        before = 0
        since = SystemClock.elapsedRealtime()
        elapsed = 0.0
        phase = Phase.RECORDING
        ticker = app.scope.launch {
            while (true) {
                delay(250)
                if (phase == Phase.RECORDING) elapsed = (before + SystemClock.elapsedRealtime() - since) / 1000.0
            }
        }
        // The paath started from the lock screen or headphones: paused again. The recording waits for Resume.
        watch = app.scope.launch { snapshotFlow { app.playback.isPlaying }.collect { if (it) app.playback.pause() } }
    }

    fun pause() {
        if (phase != Phase.RECORDING) return
        runCatching { recorder?.pause() }.onFailure { Log.w(TAG, "Couldn't pause", it) }
        before += SystemClock.elapsedRealtime() - since
        elapsed = before / 1000.0
        phase = Phase.PAUSED
    }

    fun resume() {
        if (phase != Phase.PAUSED || !focus.take()) return
        runCatching { recorder?.resume() }.onSuccess {
            since = SystemClock.elapsedRealtime()
            phase = Phase.RECORDING
        }.onFailure { Log.w(TAG, "Couldn't resume", it) }
    }

    /** Ends the recording and gives its file, or null when nothing was recorded. */
    fun finish(): File? {
        if (!isGoing) return null
        val done = file
        // It throws when it was stopped before any sound was written.
        val whole = runCatching { recorder?.stop() }.isSuccess
        tearDown()
        phase = if (whole) Phase.IDLE else Phase.FAILED
        if (!whole) done?.delete()
        return done.takeIf { whole }
    }

    /** Stops and throws the recording away. */
    fun cancel() {
        if (!isGoing) return
        runCatching { recorder?.stop() }
        file?.delete()
        tearDown()
        phase = Phase.IDLE
        elapsed = 0.0
    }

    private fun tearDown() {
        ticker?.cancel()
        watch?.cancel()
        recorder?.release()
        recorder = null
        file = null
        focus.giveBack()
    }

    private companion object { const val TAG = "AmritBani" }
}
