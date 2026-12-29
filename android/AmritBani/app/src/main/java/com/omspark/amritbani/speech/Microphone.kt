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
import com.omspark.amritbani.TestLaunch
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.concurrent.thread

/** The last 30 seconds heard. The microphone's thread adds to it; a look takes a copy. */
class AudioRing(private val capacity: Int = KirtanModel.SAMPLES) {
    private val buffer = FloatArray(capacity)
    private var next = 0
    private var filled = 0

    @Synchronized
    fun append(samples: ShortArray, count: Int) {
        for (i in 0 until count) {
            buffer[next] = samples[i] / 32768f
            next = (next + 1) % capacity
        }
        filled = minOf(capacity, filled + count)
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
 * The microphone at 16 kHz mono, into a ring, with nothing done to the sound where the phone allows that, so singing
 * and instruments come through as they are. [onBroken], on the main thread: Android's sound service stopped giving any.
 */
class Microphone(private val context: Context, private val ring: AudioRing, private val onBroken: () -> Unit) {
    @Volatile private var on = false
    private var worker: Thread? = null

    /** Throws when the microphone won't start. */
    @SuppressLint("MissingPermission")          // the screens ask first
    fun start() {
        stop()
        ring.clear()
        TestLaunch.listenFile?.let { return play(File(it)) }
        val manager = context.getSystemService(AudioManager::class.java)
        val plain = manager.getProperty(AudioManager.PROPERTY_SUPPORT_AUDIO_SOURCE_UNPROCESSED) == "true"
        val source = if (plain) MediaRecorder.AudioSource.UNPROCESSED else MediaRecorder.AudioSource.VOICE_RECOGNITION
        val smallest = AudioRecord.getMinBufferSize(KirtanModel.SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val recorder = AudioRecord(source, KirtanModel.SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(smallest, 32_000))
        try {
            if (recorder.state != AudioRecord.STATE_INITIALIZED) throw IOException("The microphone isn't available")
            recorder.startRecording()
            if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) throw IOException("The microphone didn't start")
        } catch (e: Exception) {
            recorder.release()
            throw e
        }
        on = true
        worker = thread(name = "microphone") {
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            val chunk = ShortArray(KirtanModel.SAMPLE_RATE / 10)
            while (on) {
                val n = recorder.read(chunk, 0, chunk.size)
                if (n < 0) {
                    if (on) Handler(Looper.getMainLooper()).post(onBroken)
                    break
                }
                ring.append(chunk, n)
            }
            runCatching { recorder.stop() }
            recorder.release()
        }
    }

    fun stop() {
        on = false
        worker?.join(1000)
        worker = null
    }

    /** For tests: a file of 16 kHz mono 16-bit sound in place of the microphone, at its own pace. */
    private fun play(file: File) {
        val sound = ByteBuffer.wrap(file.readBytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
        on = true
        worker = thread(name = "microphone-test") {
            val chunk = ShortArray(KirtanModel.SAMPLE_RATE / 10)
            while (on && sound.hasRemaining()) {
                val n = minOf(chunk.size, sound.remaining())
                sound.get(chunk, 0, n)
                ring.append(chunk, n)
                Thread.sleep(100)
            }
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
