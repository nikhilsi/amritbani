package com.omspark.amritbani.speech

import android.util.Log
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.LinkedBlockingQueue
import kotlin.concurrent.thread

/**
 * Writes sound to a file as plain AAC packets, the form Android's own recorder gives FamilyRecorder: whatever happens to
 * the app, it can be played up to where it stopped. The packets are made and written on a thread of their own, so the
 * microphone never waits for them. Throws when the file or the encoder can't be opened.
 */
class RecordingWriter(file: File, private val level: RecordingLevel) {
    private val out = FileOutputStream(file)
    private val encoder = try {
        AacEncoder { packet, info ->
            val bytes = ByteArray(HEADER + info.size)
            header(bytes.size).copyInto(bytes)
            packet.position(info.offset)
            packet.get(bytes, HEADER, info.size)
            out.write(bytes)
        }
    } catch (e: Exception) {
        out.close()
        throw e
    }
    private val waiting = LinkedBlockingQueue<FloatArray>()
    private var samples = 0L

    /** Something couldn't be written: the phone is full, perhaps. What was written before it stays. */
    @Volatile var hasFailed = false; private set

    /** Seconds given to it so far. */
    val seconds: Double get() = samples.toDouble() / AudioFiles.RATE

    private val worker = thread(name = "recording") {
        try {
            while (true) {
                val sound = waiting.take()
                if (sound === END) break
                encoder.write(level.apply(sound))
            }
            encoder.finish()
        } catch (e: Exception) {
            Log.w("AmritBani", "The recording can't be written", e)
            hasFailed = true
        } finally {
            encoder.close()
            out.close()
        }
    }

    fun write(sound: FloatArray) {
        samples += sound.size
        waiting.put(sound)
    }

    /** Ends the file, once all that was given to it is in it. */
    fun close() {
        waiting.put(END)
        worker.join()
    }

    private companion object {
        val END = FloatArray(0)
        const val HEADER = 7

        /** What goes before each packet (ADTS): AAC-LC, 44.1 kHz, one channel, and the packet's [size] with this header. */
        fun header(size: Int): ByteArray = byteArrayOf(
            0xFF.toByte(), 0xF1.toByte(), 0x50, (0x40 or (size shr 11)).toByte(), (size shr 3).toByte(), ((size and 7 shl 5) or 0x1F).toByte(), 0xFC.toByte(),
        )
    }
}
