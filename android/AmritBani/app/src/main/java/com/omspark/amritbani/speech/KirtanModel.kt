package com.omspark.amritbani.speech

import com.google.ai.edge.litert.Accelerator
import com.google.ai.edge.litert.CompiledModel
import java.io.Closeable
import java.io.File
import java.io.InputStream
import kotlinx.serialization.json.Json

/**
 * The kirtan-trained IndicConformer (karansea/indicconformer-stt-pa-ctc-shabad-preview, MIT) on LiteRT, converted by
 * scripts/trials/2026-12-28-android-model/convert.py. It takes 30 seconds of 16 kHz sound; shorter sound is padded with
 * silence and its true length passed in. It gives a score per letter piece per frame, which KirtanDecoder turns into
 * Gurmukhi words. One look at a time, whichever thread asks.
 */
class KirtanModel(file: File, weights: File, vocabulary: InputStream) : Hears, Closeable {
    private val vocab: List<String> = vocabulary.bufferedReader().use { Json.decodeFromString(it.readText()) }
    private val model = CompiledModel.create(file.path, CompiledModel.Options(Accelerator.CPU).apply {
        cpuOptions = CompiledModel.CpuOptions(minOf(4, Runtime.getRuntime().availableProcessors()), null, weights.path)
    })
    private val inputs = buffers { model.createInputBuffers() }
    private val outputs = buffers { model.createOutputBuffers() }
    private var closed = false

    private fun <T> buffers(make: () -> T): T = try { make() } catch (e: Exception) { model.close(); throw e }

    /** The words heard in up to 30 seconds of 16 kHz mono sound, or in the last 30 seconds of more. */
    @Synchronized
    override fun words(samples: FloatArray): List<HeardWord> {
        check(!closed)
        val length = minOf(samples.size, SAMPLES)
        inputs[0].writeFloat(FloatArray(SAMPLES).also { samples.copyInto(it, 0, samples.size - length, samples.size) })
        inputs[1].writeInt(intArrayOf(length))
        model.run(inputs, outputs)
        val scores = outputs[0].readFloat()
        val pieces = vocab.size + 1                 // the last one is "nothing here"
        val frames = minOf(outputs[1].readInt()[0], scores.size / pieces)
        val best = IntArray(frames) { t ->
            var at = 0
            for (v in 1 until pieces) if (scores[t * pieces + v] > scores[t * pieces + at]) at = v
            at
        }
        return KirtanDecoder.words(best, pieces - 1, vocab, length.toDouble() / SAMPLE_RATE)
    }

    @Synchronized
    override fun close() {
        if (closed) return
        closed = true
        (inputs + outputs).forEach { it.close() }
        model.close()
    }

    companion object {
        const val SAMPLE_RATE = 16_000
        const val SAMPLES = 30 * SAMPLE_RATE
    }
}
