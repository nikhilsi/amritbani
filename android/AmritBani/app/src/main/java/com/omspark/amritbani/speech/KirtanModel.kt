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
 * Gurmukhi words and KirtanTiming follows a known shabad by. One look at a time, whichever thread asks.
 */
class KirtanModel(file: File, weights: File, vocabulary: InputStream) : Hears, Scores, Closeable {
    override val vocab: List<String> = vocabulary.bufferedReader().use { Json.decodeFromString(it.readText()) }
    private val model = CompiledModel.create(file.path, CompiledModel.Options(Accelerator.CPU).apply {
        cpuOptions = CompiledModel.CpuOptions(minOf(4, Runtime.getRuntime().availableProcessors()), null, weights.path)
    })
    private val inputs = buffers { model.createInputBuffers() }
    private val outputs = buffers { model.createOutputBuffers() }
    private var closed = false

    private fun <T> buffers(make: () -> T): T = try { make() } catch (e: Exception) { model.close(); throw e }

    /** The model's output for a clip: each frame's scores one after another, its frames, and the samples it heard. */
    private class Output(val scores: FloatArray, val frames: Int, val samples: Int)

    private val pieces = vocab.size + 1             // the last one is "nothing here"

    /** The words heard in up to 30 seconds of 16 kHz mono sound, or in the last 30 seconds of more. */
    override fun words(samples: FloatArray): List<HeardWord> {
        val out = predict(samples)
        val best = IntArray(out.frames) { t ->
            var at = 0
            for (v in 1 until pieces) if (out.scores[t * pieces + v] > out.scores[t * pieces + at]) at = v
            at
        }
        return KirtanDecoder.words(best, pieces - 1, vocab, out.samples.toDouble() / SAMPLE_RATE)
    }

    override fun eachFrame(samples: FloatArray, body: (Int, FloatArray) -> Unit) {
        val out = predict(samples)
        val row = FloatArray(pieces)
        for (t in 0 until out.frames) {
            out.scores.copyInto(row, 0, t * pieces, (t + 1) * pieces)
            body(t, row)
        }
    }

    @Synchronized
    private fun predict(samples: FloatArray): Output {
        check(!closed)
        val length = minOf(samples.size, SAMPLES)
        inputs[0].writeFloat(FloatArray(SAMPLES).also { samples.copyInto(it, 0, samples.size - length, samples.size) })
        inputs[1].writeInt(intArrayOf(length))
        model.run(inputs, outputs)
        val scores = outputs[0].readFloat()
        return Output(scores, minOf(outputs[1].readInt()[0], scores.size / pieces), length)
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
