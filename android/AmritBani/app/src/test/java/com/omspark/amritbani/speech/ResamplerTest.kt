package com.omspark.amritbani.speech

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin
import kotlin.math.sqrt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ResamplerTest {
    private fun tone(hz: Double, rate: Int, seconds: Double) = FloatArray((rate * seconds).toInt()) { sin(2 * PI * hz * it / rate).toFloat() }

    /** The same sound whether it comes in one piece or in many of odd sizes. */
    private fun run(from: Int, to: Int, input: FloatArray, piece: Int): FloatArray {
        val r = Resampler(from, to)
        var out = FloatArray(0)
        for (i in input.indices step piece) out += r.push(input.copyOfRange(i, minOf(input.size, i + piece)), last = i + piece >= input.size)
        return out
    }

    private fun rms(x: FloatArray) = sqrt(x.sumOf { it.toDouble() * it } / x.size)

    @Test fun aToneKeepsItsPitchAndItsTime() {
        for ((from, to) in listOf(44_100 to 16_000, 48_000 to 16_000, 8_000 to 16_000, 16_000 to 44_100, 22_050 to 44_100)) {
            val out = run(from, to, tone(440.0, from, 1.0), 1024)
            assertEquals("$from to $to", to.toDouble(), out.size.toDouble(), 2.0)
            val want = tone(440.0, to, 1.0)
            val middle = to / 10 until to * 9 / 10
            assertTrue("$from to $to", middle.all { abs(out[it] - want[it]) < 0.01 })
        }
    }

    @Test fun whatTheLowerRateCantHoldGoes() {
        val out = run(44_100, 16_000, tone(12_000.0, 44_100, 1.0), 4096)
        assertTrue("a 12 kHz tone doesn't come back as another one", rms(out) < 0.01)
    }

    @Test fun theSizeOfThePiecesDoesntMatter() {
        val input = tone(1000.0, 44_100, 0.5)
        val whole = run(44_100, 16_000, input, input.size)
        for (piece in listOf(1, 7, 1000)) {
            val out = run(44_100, 16_000, input, piece)
            assertEquals(whole.size, out.size)
            assertTrue(out.indices.all { abs(out[it] - whole[it]) < 1e-5 })
        }
    }
}
