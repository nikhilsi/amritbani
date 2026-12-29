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
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Records a family member reciting a bani, as AAC, mono, 64 kbps, with Start, Pause and Finish, as iOS's
 * FamilyRecorder.swift. A call or leaving the app pauses it, and it goes on only with Resume, so nothing is recorded
 * that wasn't meant to be.
 *
 * It writes plain AAC, where every moment already recorded can be played even if Android closes the app in the middle.
 * It never deletes what it wrote: FamilyVoices looks after the file.
 */
class FamilyRecorder(private val app: AmritBaniApp) {
    enum class Phase { IDLE, RECORDING, PAUSED, FAILED }

    var phase by mutableStateOf(Phase.IDLE); private set
    /** Seconds recorded so far. */
    var elapsed by mutableDoubleStateOf(0.0); private set
    val isGoing get() = phase == Phase.RECORDING || phase == Phase.PAUSED
    /** False once something went wrong, a full phone perhaps: what's recorded so far can only be finished. */
    var canResume by mutableStateOf(true); private set

    private var recorder: MediaRecorder? = null
    private var ticker: Job? = null
    private var watch: Job? = null
    private val focus = SoundFocus(app) { pause() }
    /** The recording's clock: what was recorded before the last pause, and when it last started. */
    private var before = 0L
    private var since = 0L

    fun start(file: File) {
        if (isGoing) return
        app.playback.pause()
        app.playback.keepPlace()        // Play from headphones mustn't move a finished set's screen under the recording
        val r = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(app) else @Suppress("DEPRECATION") MediaRecorder()
        try {
            if (!focus.take()) throw IllegalStateException("The sound is in use")
            r.setAudioSource(MediaRecorder.AudioSource.MIC)
            r.setOutputFormat(MediaRecorder.OutputFormat.AAC_ADTS)
            r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            r.setAudioSamplingRate(AudioFiles.RATE)
            r.setAudioChannels(1)
            r.setAudioEncodingBitRate(AudioFiles.BITS)
            r.setOutputFile(file.path)
            r.setOnErrorListener { _, what, extra -> broke("error $what $extra") }
            r.setOnInfoListener { _, what, extra -> if (what != MediaRecorder.MEDIA_RECORDER_INFO_UNKNOWN) broke("info $what $extra") }
            r.prepare()
            r.start()
        } catch (e: Exception) {
            Log.w(TAG, "Recording didn't start", e)
            r.release()
            focus.giveBack()
            phase = Phase.FAILED
            return
        }
        recorder = r
        canResume = true
        before = 0
        since = SystemClock.elapsedRealtime()
        elapsed = 0.0
        phase = Phase.RECORDING
        ticker = app.scope.launch {
            var size = 0L
            var grew = SystemClock.elapsedRealtime()
            while (true) {
                delay(250)
                val now = SystemClock.elapsedRealtime()
                if (phase != Phase.RECORDING) {
                    grew = now
                    continue
                }
                elapsed = (before + now - since) / 1000.0
                // On a full phone Android's recorder stops writing without a word.
                if (file.length() > size) {
                    size = file.length()
                    grew = now
                } else if (now - grew > 5000) broke("the file stopped growing")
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
        if (phase != Phase.PAUSED || !canResume || !focus.take()) return
        runCatching { recorder?.resume() }.onSuccess {
            since = SystemClock.elapsedRealtime()
            phase = Phase.RECORDING
        }.onFailure { broke("couldn't resume: $it") }
    }

    private fun broke(what: String) {
        Log.w(TAG, "The recording can't go on: $what")
        pause()
        canResume = false
    }

    /** Ends the recording. What was recorded stays in the file. */
    fun finish() {
        if (!isGoing) return
        pause()
        runCatching { recorder?.stop() }.onFailure { Log.w(TAG, "The recorder didn't stop cleanly", it) }
        tearDown()
        phase = Phase.IDLE
    }

    private fun tearDown() {
        ticker?.cancel()
        watch?.cancel()
        recorder?.release()
        recorder = null
        focus.giveBack()
    }

    private companion object { const val TAG = "AmritBani" }
}
