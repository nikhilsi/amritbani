package com.omspark.amritbani.speech

import android.content.Context
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.net.Uri
import java.io.Closeable
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.min
import kotlin.math.sin

/**
 * A recording as mono samples at [rate], read a piece at a time, from any audio file Android can decode. Both channels
 * of a stereo one are mixed. [from] and [to] pick a stretch of it, in seconds.
 */
class AudioReader(private val extractor: MediaExtractor, private val rate: Int, private val from: Double = 0.0, to: Double = Double.MAX_VALUE) : SampleSource, Closeable {
    constructor(file: File, rate: Int = KirtanModel.SAMPLE_RATE, from: Double = 0.0, to: Double = Double.MAX_VALUE) :
        this(MediaExtractor().apply { setDataSource(file.path) }, rate, from, to)

    private val format: MediaFormat
    private val codec: MediaCodec
    private val info = MediaCodec.BufferInfo()
    private var resampler: Resampler? = null
    private var channels = 1
    private var sourceRate = 0
    private var isFloat = false
    private var fed = false
    private var done = false
    private val fromUs = (from * 1_000_000).toLong()
    private val toUs = if (to == Double.MAX_VALUE) Long.MAX_VALUE else (to * 1_000_000).toLong()

    override val duration: Double

    init {
        val track = (0 until extractor.trackCount).firstOrNull { extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true }
            ?: throw IOException("No sound in the file").also { extractor.release() }
        format = extractor.getTrackFormat(track)
        extractor.selectTrack(track)
        val whole = if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) / 1e6 else 0.0
        duration = min(whole, to) - from
        if (from > 0) extractor.seekTo(fromUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
        var made: MediaCodec? = null
        codec = try {
            MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!).also { made = it; it.configure(format, null, null, 0); it.start() }
        } catch (e: Exception) {
            made?.release()
            extractor.release()
            throw IOException("Android can't decode the file", e)
        }
        readFormat(format)
    }

    private fun readFormat(f: MediaFormat) {
        channels = f.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        isFloat = f.containsKey(MediaFormat.KEY_PCM_ENCODING) && f.getInteger(MediaFormat.KEY_PCM_ENCODING) == android.media.AudioFormat.ENCODING_PCM_FLOAT
        val now = f.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        if (now != sourceRate) resampler = Resampler(now, rate)
        sourceRate = now
    }

    override fun read(): FloatArray? {
        while (!done) {
            if (!fed) feed()
            val i = codec.dequeueOutputBuffer(info, 10_000)
            if (i == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) readFormat(codec.outputFormat)
            if (i < 0) continue
            val samples = mono(codec.getOutputBuffer(i)!!, info)
            codec.releaseOutputBuffer(i, false)
            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) done = true
            val out = resampler!!.push(samples, last = done)
            if (out.isNotEmpty()) return out
        }
        return null
    }

    private fun feed() {
        val i = codec.dequeueInputBuffer(10_000)
        if (i < 0) return
        val n = extractor.readSampleData(codec.getInputBuffer(i)!!, 0)
        if (n < 0 || extractor.sampleTime > toUs) {
            codec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            fed = true
        } else {
            codec.queueInputBuffer(i, 0, n, extractor.sampleTime, 0)
            extractor.advance()
        }
    }

    /** One decoded buffer, its channels mixed, with what's outside the stretch asked for left out. */
    private fun mono(buffer: ByteBuffer, info: MediaCodec.BufferInfo): FloatArray {
        buffer.position(info.offset).limit(info.offset + info.size)
        val data = buffer.slice().order(ByteOrder.nativeOrder())
        val frames = info.size / (if (isFloat) 4 else 2) / channels
        fun frameAt(us: Long): Int = ((us - info.presentationTimeUs).toDouble() * sourceRate / 1e6).toLong().coerceIn(0, frames.toLong()).toInt()
        val first = if (fromUs == 0L) 0 else frameAt(fromUs)
        val end = if (toUs == Long.MAX_VALUE) frames else frameAt(toUs)
        if (end <= first) return FloatArray(0)
        val floats = if (isFloat) data.asFloatBuffer() else null
        val shorts = if (isFloat) null else data.asShortBuffer()
        return FloatArray(end - first) { f ->
            var sum = 0f
            for (c in 0 until channels) {
                val at = (first + f) * channels + c
                sum += floats?.get(at) ?: (shorts!!.get(at) / 32768f)
            }
            sum / channels
        }
    }

    /** The whole stretch at once. */
    fun all(): FloatArray {
        var out = FloatArray(((duration + 1) * rate).toInt().coerceAtLeast(rate))
        var n = 0
        while (true) {
            val piece = read() ?: break
            if (n + piece.size > out.size) out = out.copyOf(maxOf(out.size * 2, n + piece.size))
            piece.copyInto(out, n)
            n += piece.size
        }
        return out.copyOf(n)
    }

    override fun close() {
        runCatching { codec.stop() }
        codec.release()
        extractor.release()
    }
}

/**
 * Changes a stream's sample rate, keeping only what the lower of the two rates can hold (a windowed sinc). Give it
 * the samples as they come, and [push] gives back what's ready.
 */
class Resampler(private val from: Int, private val to: Int) {
    private val step = from.toDouble() / to
    /** The filter's reach on each side, in the source's samples. */
    private val reach = if (from == to) 0 else ceil(LOBES * maxOf(1.0, step)).toInt()
    /** The filter at STEPS places between two samples. */
    private val table = if (from == to) FloatArray(0) else FloatArray((reach + 1) * STEPS + 1) { i ->
        val cutoff = minOf(1.0, 1 / step) * 0.94                // of the source's own limit
        val x = i.toDouble() / STEPS
        val sinc = if (i == 0) 1.0 else sin(PI * cutoff * x) / (PI * cutoff * x)
        if (x >= reach) 0f else (cutoff * sinc * (0.5 + 0.5 * cos(PI * x / reach))).toFloat()
    }
    /** The samples still needed, and where the first of them is in the stream. */
    private var held = FloatArray(reach)
    private var start = -reach.toLong()
    private var made = 0L

    fun push(samples: FloatArray, last: Boolean = false): FloatArray {
        if (from == to) return samples
        held += samples
        if (last) held += FloatArray(reach)
        val end = start + held.size                             // one past the last sample held
        var count = 0
        while (floor((made + count) * step).toLong() + reach < end) count += 1
        val out = FloatArray(count) { n ->
            val at = (made + n) * step
            val middle = floor(at).toLong()
            var sum = 0f
            for (k in middle - reach + 1..middle + reach) {
                val i = (k - start).toInt()
                if (i in held.indices) sum += held[i] * table[(abs(k - at) * STEPS + 0.5).toInt()]
            }
            sum
        }
        made += count
        val keep = (floor(made * step).toLong() - reach).coerceIn(start, end)
        held = held.copyOfRange((keep - start).toInt(), held.size)
        start = keep
        return out
    }

    private companion object {
        const val LOBES = 12
        const val STEPS = 256
    }
}

object AudioFiles {
    const val RATE = 44_100
    const val BITS = 64_000

    /** A recording's length in seconds, or null when the file doesn't say. */
    fun duration(file: File): Double? = withSound(file) { format, _ ->
        if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) / 1e6 else null
    }

    private fun <T> withSound(file: File, work: (MediaFormat, MediaExtractor) -> T): T {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(file.path)
            val track = (0 until extractor.trackCount).firstOrNull { extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true }
                ?: throw IOException("No sound in the file")
            extractor.selectTrack(track)
            return work(extractor.getTrackFormat(track), extractor)
        } finally {
            extractor.release()
        }
    }

    /**
     * The recorder's plain AAC as an m4a, the same sound in a file that says how long it is and where each second is.
     * Gives its length in seconds.
     */
    fun toM4a(aac: File, target: File): Double = withSound(aac) { format, extractor ->
        val muxer = MediaMuxer(target.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var finished = false
        try {
            val track = muxer.addTrack(format)
            muxer.start()
            val buffer = ByteBuffer.allocate(1 shl 16)
            val info = MediaCodec.BufferInfo()
            val rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            var packets = 0L
            while (true) {
                val n = extractor.readSampleData(buffer, 0)
                if (n < 0) break
                // Each packet is 1024 samples, so the times are counted, not guessed from the file's size.
                info.set(0, n, packets * 1024 * 1_000_000 / rate, MediaCodec.BUFFER_FLAG_KEY_FRAME)
                muxer.writeSampleData(track, buffer, info)
                packets += 1
                extractor.advance()
            }
            if (packets == 0L) throw IOException("No sound in the file")
            muxer.stop()
            finished = true
            packets * 1024.0 / rate
        } finally {
            runCatching { muxer.release() }
            if (!finished) target.delete()
        }
    }

    /**
     * A chosen recording as AAC, mono, 64 kbps in an m4a: about 30 MB an hour, and a tap on a line lands exactly.
     * [checkCancelled] throws when the work should stop. Throws when Android can't decode it.
     */
    fun importAudio(context: Context, source: Uri, target: File, progress: (Double) -> Unit = {}, checkCancelled: () -> Unit = {}) {
        val extractor = MediaExtractor().apply { setDataSource(context, source, null) }
        AudioReader(extractor, RATE).use { reader ->
            val format = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, RATE, 1).apply {
                setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                setInteger(MediaFormat.KEY_BIT_RATE, BITS)
                setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 1 shl 16)
            }
            val encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
            val muxer = MediaMuxer(target.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            var finished = false
            try {
                encoder.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                encoder.start()
                val info = MediaCodec.BufferInfo()
                var track = -1
                var sent = 0L                                   // samples given to the encoder
                var piece: FloatArray? = reader.read()
                var at = 0
                var ended = false
                while (true) {
                    checkCancelled()
                    if (!ended) {
                        val i = encoder.dequeueInputBuffer(10_000)
                        if (i >= 0) {
                            val into = encoder.getInputBuffer(i)!!.order(ByteOrder.nativeOrder())
                            val time = sent * 1_000_000 / RATE
                            var n = 0
                            while (into.remaining() >= 2) {
                                val now = piece ?: break
                                if (at == now.size) {
                                    piece = reader.read()
                                    at = 0
                                    continue
                                }
                                into.putShort((now[at++] * 32767).toInt().coerceIn(-32768, 32767).toShort())
                                n += 1
                            }
                            sent += n
                            ended = piece == null
                            encoder.queueInputBuffer(i, 0, n * 2, time, if (ended) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
                            if (reader.duration > 0) progress(min(1.0, sent.toDouble() / RATE / reader.duration))
                        }
                    }
                    val o = encoder.dequeueOutputBuffer(info, if (ended) 10_000 else 0)
                    if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        track = muxer.addTrack(encoder.outputFormat)
                        muxer.start()
                    }
                    if (o < 0) continue
                    if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0 && info.size > 0) muxer.writeSampleData(track, encoder.getOutputBuffer(o)!!, info)
                    encoder.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                }
                if (sent == 0L) throw IOException("No sound in the file")
                muxer.stop()
                finished = true
            } finally {
                runCatching { encoder.stop() }
                encoder.release()
                runCatching { muxer.release() }
                if (!finished) target.delete()
            }
        }
    }
}
