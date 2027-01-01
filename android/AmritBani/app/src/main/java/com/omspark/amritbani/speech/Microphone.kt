package com.omspark.amritbani.speech

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.util.Log
import com.omspark.amritbani.TestLaunch
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.ShortBuffer
import kotlin.concurrent.thread

/** The last sound heard, [capacity] samples of it. The microphone's thread adds to it; a look takes a copy. */
class AudioRing(private val capacity: Int) {
    private val buffer = FloatArray(capacity)
    private var next = 0
    private var filled = 0

    @Synchronized
    fun append(samples: FloatArray) {
        for (sample in samples) {
            buffer[next] = sample
            next = (next + 1) % capacity
        }
        filled = minOf(capacity, filled + samples.size)
    }

    /** The samples held, oldest first. */
    @Synchronized
    fun snapshot(): FloatArray =
        if (filled < capacity) buffer.copyOf(filled) else buffer.copyOfRange(next, capacity) + buffer.copyOf(next)

    @Synchronized
    fun clear() {
        next = 0
        filled = 0
    }
}

/**
 * The microphone, with nothing done to the sound where the phone allows that, so singing and instruments come through as
 * they are. It keeps the last 30 seconds twice: at 16 kHz for the model, and as they came for a recording.
 *
 * A recording of kirtan can carry on from it (#804, docs/record-shabad-spec.md R5): [record] writes those 30 seconds
 * first and goes on with what comes next, so the singing heard before Record was tapped is in the recording, with no gap
 * where the two meet. [onBroken], on the main thread: Android's sound service stopped giving any.
 */
class Microphone(private val context: Context, var onBroken: () -> Unit) : SoundRecorder {
    /** The last 30 seconds at 16 kHz, for the model. */
    val heard = AudioRing(KirtanModel.SAMPLES)
    /** The same 30 seconds as they came, until a recording takes them. */
    private val before = AudioRing(30 * AudioFiles.RATE)
    private var writer: RecordingWriter? = null

    @Volatile private var on = false
    private var worker: Thread? = null
    /** For tests: a file's 16 kHz mono 16-bit sound in place of the microphone's. */
    private var testSound: ShortBuffer? = null

    /** Turns it on, with nothing heard yet. Throws when it won't start. */
    fun start() {
        stop()
        heard.clear()
        before.clear()
        testSound = TestLaunch.listenFile?.let { ByteBuffer.wrap(File(it).readBytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer() }
        listen()
    }

    override fun stop() {
        quiet()
        writer?.close()
        writer = null
    }

    // Recording

    /**
     * Starts a recording with the seconds heard so far, and goes on with what comes next. It's made as loud as one
     * started from a page (RecordingLevel). Throws when it can't be written.
     */
    fun record(file: File) = synchronized(before) {
        val heardSoFar = before.snapshot()
        before.clear()
        writer = RecordingWriter(file, RecordingLevel(heardSoFar, AudioFiles.RATE)).apply { write(heardSoFar) }
    }

    override val seconds: Double get() = synchronized(before) { writer?.seconds ?: 0.0 }
    override val isWorking: Boolean get() = writer?.hasFailed != true

    override fun pause() = quiet()

    override fun resume(): Boolean = try {
        listen()
        true
    } catch (e: Exception) {
        Log.w("AmritBani", "The microphone didn't come back", e)
        false
    }

    // The sound

    private fun listen() {
        val test = testSound
        val recorder = if (test == null) open() else null
        on = true
        worker = thread(name = "microphone") { if (recorder != null) read(recorder) else if (test != null) play(test) }
    }

    private fun quiet() {
        on = false
        worker?.join(1000)
        worker = null
    }

    @SuppressLint("MissingPermission")          // the screens ask first
    private fun open(): AudioRecord {
        val manager = context.getSystemService(AudioManager::class.java)
        val plain = manager.getProperty(AudioManager.PROPERTY_SUPPORT_AUDIO_SOURCE_UNPROCESSED) == "true"
        val source = if (plain) MediaRecorder.AudioSource.UNPROCESSED else MediaRecorder.AudioSource.VOICE_RECOGNITION
        val smallest = AudioRecord.getMinBufferSize(AudioFiles.RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        // Two seconds of room, so nothing is lost while a recording is being set up.
        val recorder = AudioRecord(source, AudioFiles.RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(smallest, 4 * AudioFiles.RATE))
        try {
            if (recorder.state != AudioRecord.STATE_INITIALIZED) throw IOException("The microphone isn't available")
            recorder.startRecording()
            if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) throw IOException("The microphone didn't start")
        } catch (e: Exception) {
            recorder.release()
            throw e
        }
        return recorder
    }

    private fun read(recorder: AudioRecord) {
        Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
        val toModel = Resampler(AudioFiles.RATE, KirtanModel.SAMPLE_RATE)
        val chunk = ShortArray(AudioFiles.RATE / 10)
        while (on) {
            val n = recorder.read(chunk, 0, chunk.size)
            if (n < 0) {
                if (on) Handler(Looper.getMainLooper()).post { onBroken() }
                break
            }
            val sound = FloatArray(n) { chunk[it] / 32768f }
            keep(sound, toModel.push(sound))
        }
        runCatching { recorder.stop() }
        recorder.release()
    }

    /** The test file at its own pace. The model hears it as it is; a recording gets it at the recording's rate. */
    private fun play(sound: ShortBuffer) {
        val toRecording = Resampler(KirtanModel.SAMPLE_RATE, AudioFiles.RATE)
        while (on && sound.hasRemaining()) {
            val part = FloatArray(minOf(KirtanModel.SAMPLE_RATE / 10, sound.remaining())) { sound.get() / 32768f }
            keep(toRecording.push(part), part)
            Thread.sleep(100)
        }
    }

    private fun keep(sound: FloatArray, forModel: FloatArray) {
        heard.append(forModel)
        synchronized(before) {
            val writer = writer
            if (writer != null) writer.write(sound) else before.append(sound)
        }
    }

    companion object {
        fun allowed(context: Context): Boolean =
            TestLaunch.listenFile != null || context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
    }
}

/**
 * The phone's sound, for a while: other apps go quiet while AmritBani listens or records. [onLost] is called when a
 * call or another app takes it back.
 */
class SoundFocus(context: Context, private val onLost: () -> Unit) {
    private val manager = context.getSystemService(AudioManager::class.java)
    private val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
        .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build())
        .setOnAudioFocusChangeListener({ change -> if (change < 0) onLost() }, Handler(Looper.getMainLooper()))
        .build()

    /** False when a call has the sound. */
    fun take(): Boolean = manager.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED

    fun giveBack() { manager.abandonAudioFocusRequest(request) }
}
