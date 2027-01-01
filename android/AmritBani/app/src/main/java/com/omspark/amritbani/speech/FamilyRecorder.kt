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
 * What a recording is made with: Android's own recorder (PhoneRecorder), or Find by listening's Microphone, which starts
 * it with what it had already heard. Either way its file is plain AAC, and it stays open through a pause.
 */
interface SoundRecorder {
    /** Seconds recorded so far. */
    val seconds: Double
    /** False once nothing more gets into the file, on a full phone perhaps. Asked a few times a second. */
    val isWorking: Boolean
    fun pause()
    /** Goes on in the same file. False when the phone doesn't give the microphone just now. */
    fun resume(): Boolean
    /** Ends it. What was recorded stays in the file. */
    fun stop()
}

/**
 * Records a family member reciting a bani, or a shabad (#804), as AAC, mono, 64 kbps, with Start, Pause and Finish, as
 * iOS's FamilyRecorder.swift. A call or leaving the app pauses it, and it goes on only with Resume, so nothing is recorded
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
    /** Resume was tapped, and the phone hasn't given the microphone back yet. */
    var isResuming by mutableStateOf(false); private set
    /** False once something went wrong, a full phone perhaps: what's recorded so far can only be finished. */
    var canResume by mutableStateOf(true); private set

    private var recorder: SoundRecorder? = null
    private var ticker: Job? = null
    private var watch: Job? = null
    private var resuming: Job? = null
    private val focus = SoundFocus(app) { pause() }

    /** Starts from nothing. */
    fun start(file: File) = begin { PhoneRecorder(app, file) }

    /** Goes on with Find by listening's microphone, from the 30 seconds before now. */
    fun take(microphone: Microphone, file: File) {
        begin {
            microphone.onBroken = ::askAgain
            microphone.record(file)
            microphone
        }
        if (!isGoing) microphone.stop()
    }

    private fun begin(make: () -> SoundRecorder) {
        if (isGoing) return
        app.playback.pause()
        app.playback.keepPlace()        // Play from headphones mustn't move a finished set's screen under the recording
        recorder = try {
            if (!focus.take()) throw IllegalStateException("The sound is in use")
            make()
        } catch (e: Exception) {
            Log.w(TAG, "Recording didn't start", e)
            focus.giveBack()
            phase = Phase.FAILED
            return
        }
        canResume = true
        elapsed = recorder?.seconds ?: 0.0
        phase = Phase.RECORDING
        ticker = app.scope.launch {
            while (true) {
                delay(250)
                val recorder = recorder ?: break
                if (phase == Phase.RECORDING) elapsed = recorder.seconds
                if (canResume && !recorder.isWorking) {
                    Log.w(TAG, "The recording can't go on")
                    pause()
                    canResume = false
                }
            }
        }
        // The paath started from the lock screen or headphones: paused again. The recording waits for Resume.
        watch = app.scope.launch { snapshotFlow { app.playback.isPlaying }.collect { if (it) app.playback.pause() } }
    }

    fun pause() {
        stopAsking()                    // another call came in while Resume was waiting
        if (phase != Phase.RECORDING) return
        recorder?.pause()
        elapsed = recorder?.seconds ?: elapsed
        phase = Phase.PAUSED
    }

    /**
     * Goes on with the same recording. Right after a call the phone can refuse the microphone for a while, so it's asked
     * again for up to 10 seconds, by the clock: it can't start minutes later by itself. Still paused when it never comes,
     * in the middle of a call: Finish keeps what was recorded.
     */
    fun resume() {
        if (phase != Phase.PAUSED || !canResume || isResuming) return
        isResuming = true
        resuming = app.scope.launch {
            val end = SystemClock.elapsedRealtime() + 10_000
            while (SystemClock.elapsedRealtime() < end) {
                if (focus.take() && recorder?.resume() == true) {
                    phase = Phase.RECORDING
                    break
                }
                delay(500)
            }
            isResuming = false
        }
    }

    private fun stopAsking() {
        resuming?.cancel()
        isResuming = false
    }

    /** Android's sound service let go of the microphone by itself: it's asked for again, as Resume does. */
    private fun askAgain() {
        if (phase != Phase.RECORDING) return
        pause()
        resume()
    }

    /** Ends the recording. What was recorded stays in the file. */
    fun finish() {
        if (!isGoing) return
        pause()
        ticker?.cancel()
        watch?.cancel()
        recorder?.stop()
        recorder = null
        focus.giveBack()
        phase = Phase.IDLE
    }

    private companion object { const val TAG = "AmritBani" }
}

/** Android's own recorder, for a recording started from a page and for family voices. Throws when it can't start. */
private class PhoneRecorder(app: AmritBaniApp, private val file: File) : SoundRecorder {
    private val recorder = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(app) else @Suppress("DEPRECATION") MediaRecorder()
    /** Its clock: what was recorded before the last pause, and when it last started. Null while paused. */
    private var before = 0L
    private var since: Long? = null
    /** The file's size when last asked, and when it last grew. */
    private var size = 0L
    private var grew = 0L
    private var failed = false

    init {
        try {
            recorder.setAudioSource(MediaRecorder.AudioSource.MIC)
            recorder.setOutputFormat(MediaRecorder.OutputFormat.AAC_ADTS)
            recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            recorder.setAudioSamplingRate(AudioFiles.RATE)
            recorder.setAudioChannels(1)
            recorder.setAudioEncodingBitRate(AudioFiles.BITS)
            recorder.setOutputFile(file.path)
            recorder.setOnErrorListener { _, what, extra -> broke("error $what $extra") }
            recorder.setOnInfoListener { _, what, extra -> if (what != MediaRecorder.MEDIA_RECORDER_INFO_UNKNOWN) broke("info $what $extra") }
            recorder.prepare()
            recorder.start()
        } catch (e: Exception) {
            recorder.release()
            throw e
        }
        goesOn()
    }

    private fun goesOn() {
        since = SystemClock.elapsedRealtime()
        grew = SystemClock.elapsedRealtime()
    }

    private fun broke(what: String) {
        Log.w("AmritBani", "Android's recorder stopped: $what")
        failed = true
    }

    override val seconds: Double get() = (before + (since?.let { SystemClock.elapsedRealtime() - it } ?: 0)) / 1000.0

    /** On a full phone Android's recorder stops writing without a word, so the file is watched. */
    override val isWorking: Boolean get() {
        val now = SystemClock.elapsedRealtime()
        if (file.length() > size) {
            size = file.length()
            grew = now
        } else if (since != null && now - grew > 5000) broke("the file stopped growing")
        return !failed
    }

    override fun pause() {
        runCatching { recorder.pause() }.onFailure { Log.w("AmritBani", "Couldn't pause", it) }
        since?.let { before += SystemClock.elapsedRealtime() - it }
        since = null
    }

    override fun resume(): Boolean = runCatching { recorder.resume() }.onSuccess { goesOn() }
        .onFailure { Log.w("AmritBani", "The microphone didn't come back", it) }.isSuccess

    override fun stop() {
        runCatching { recorder.stop() }.onFailure { Log.w("AmritBani", "The recorder didn't stop cleanly", it) }
        recorder.release()
    }
}
