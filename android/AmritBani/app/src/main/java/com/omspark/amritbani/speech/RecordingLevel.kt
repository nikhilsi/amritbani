package com.omspark.amritbani.speech

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

/**
 * How loud a recording that carries on from Find by listening is (#804, docs/record-shabad-spec.md R8), ported from
 * iOS's RecordingLevel.swift. That microphone gives the sound as it is, with no volume added, so the recording comes out
 * much softer than one started from a page. This makes it as loud as that one.
 *
 * The boost comes from what was heard before Record was tapped and stays the same, so the kirtan keeps its own loud and
 * soft. It's turned down only when something louder would go over the top, and comes back slowly after. [rate] is in
 * samples a second.
 */
class RecordingLevel(heard: FloatArray, rate: Int) {
    /** Samples in a tenth of a second. */
    private val step = max(1, rate / 10)

    /** Samples in 2 milliseconds: how fast it's turned down, so a drum hit isn't cut off. */
    private val quick = max(1, rate / 500)
    private val boost: Float
    private var now: Float

    init {
        val peaks = (heard.indices step step).map { peak(heard, it, min(it + step, heard.size)) }.sorted()
        // Not the very loudest: those can be a knock, or someone talking beside the phone.
        val usual = if (peaks.isEmpty()) 0f else peaks[peaks.size * 3 / 4]
        boost = if (usual > 0) min(MOST, max(1f, LOUD / usual)) else 1f
        now = boost
    }

    /** The samples at the recording's level. */
    fun apply(samples: FloatArray): FloatArray {
        val out = FloatArray(samples.size)
        for (start in samples.indices step step) {
            val end = min(start + step, samples.size)
            val peak = peak(samples, start, end)
            var next = min(boost, now * 10f.pow(BACK / 20 * (end - start) / (step * 10)))
            if (peak * next > TOP) next = TOP / peak
            // It moves evenly, so no step is heard: down at once, and back over the whole tenth of a second.
            val over = if (next < now) min(quick, end - start) else end - start
            for (i in start until end) {
                val gain = if (i - start < over) now + (next - now) * (i - start) / over else next
                out[i] = (samples[i] * gain).coerceIn(-1f, 1f)
            }
            now = next
        }
        return out
    }

    /** The loudest of the samples from [start] up to [end]. */
    private fun peak(samples: FloatArray, start: Int, end: Int): Float {
        var most = 0f
        for (i in start until end) most = max(most, abs(samples[i]))
        return most
    }

    private companion object {
        /**
         * Where the kirtan's louder moments go: three tenths of a second in four are softer than this. A recording
         * started from a page has them here.
         */
        const val LOUD = 0.21f

        /** Anything louder than this turns the boost down. */
        const val TOP = 0.9f

        /** 32 dB. A room quieter than that stays quiet, rather than all hiss. */
        const val MOST = 40f

        /** How fast it comes back after being turned down: 4 dB a second. */
        const val BACK = 4f
    }
}
