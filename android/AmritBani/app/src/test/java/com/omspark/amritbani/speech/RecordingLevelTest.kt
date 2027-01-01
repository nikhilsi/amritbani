package com.omspark.amritbani.speech

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** The loudness of a recording that carries on from Find by listening (#804), as iOS's RecordingLevelTests checks. */
class RecordingLevelTest {
    private val rate = 48_000

    private fun tone(peak: Float, seconds: Double) = FloatArray((seconds * rate).toInt()) { peak * sin(2 * PI * 300 * it / rate).toFloat() }

    private fun peak(samples: FloatArray): Float = samples.maxOf { abs(it) }

    private fun lastSecond(samples: FloatArray) = samples.copyOfRange(samples.size - rate, samples.size)

    /** The iPhone's own numbers: a microphone 24 dB softer than a page's recording. */
    @Test fun aQuietRoomIsBroughtUp() {
        val heard = tone(0.0132f, 13.0)
        val level = RecordingLevel(heard, rate)
        assertEquals(0.21f, peak(level.apply(heard)), 0.005f)
        assertEquals("soft singing stays softer", 0.105f, peak(level.apply(tone(0.0066f, 5.0))), 0.005f)
    }

    @Test fun aLoudRoomIsLeftAlone() {
        val heard = tone(0.6f, 5.0)
        assertArrayEquals(heard, RecordingLevel(heard, rate).apply(heard), 0f)
    }

    /** 40 times at most: a silent room isn't made all hiss. */
    @Test fun aVeryQuietRoomStaysQuiet() {
        val heard = tone(0.0005f, 5.0)
        assertEquals(0.02f, peak(RecordingLevel(heard, rate).apply(heard)), 0.0005f)
    }

    /**
     * Someone talks beside the phone, or it's knocked, before Record is tapped: the kirtan's own level still sets it.
     * So do quiet seconds, even more of them than of kirtan.
     */
    @Test fun whatIsHeardBesideTheKirtanDoesNotSetTheLevel() {
        val kirtan = tone(0.0132f, 10.0)
        for (other in listOf(tone(0.13f, 2.5), tone(0.0005f, 15.0))) {
            assertEquals(0.21f, peak(RecordingLevel(kirtan + other, rate).apply(kirtan)), 0.005f)
        }
    }

    /** Ten times louder after the tap: turned down within 2 milliseconds, and only those can be cut off at the top. */
    @Test fun singingThatGetsLouderIsNotCutOff() {
        val level = RecordingLevel(tone(0.0132f, 13.0), rate)
        val out = level.apply(tone(0.0132f, 1.0) + tone(0.132f, 5.0))
        assertTrue(out.count { abs(it) >= 1 } < rate / 500)
        assertEquals(0.9f, peak(lastSecond(out)), 0.02f)
    }

    /** The phone is knocked: the kirtan is softer for a moment, and comes back evenly in the seconds after. */
    @Test fun itComesBackAfterAKnock() {
        val level = RecordingLevel(tone(0.0132f, 13.0), rate)
        level.apply(tone(0.264f, 0.1))                          // 20 times louder: turned down by 13.4 dB
        val out = level.apply(tone(0.0132f, 6.0))
        assertEquals("4 dB back after a second", 0.073f, peak(out.copyOfRange(rate, rate * 11 / 10)), 0.005f)
        assertEquals("and all of it in four", 0.21f, peak(lastSecond(out)), 0.005f)
    }

    /** The microphone hands over its sound in small pieces. No step is heard between them, also as the boost comes back. */
    @Test fun smallPiecesMakeNoSteps() {
        val sound = tone(0.0132f, 5.0)
        val level = RecordingLevel(sound, rate)
        level.apply(tone(0.264f, 0.1))
        val out = (sound.indices step 4096).map { level.apply(sound.copyOfRange(it, min(it + 4096, sound.size))) }
            .reduce { all, piece -> all + piece }
        assertEquals(sound.size, out.size)
        // The gain itself, where the sound isn't near zero: never more than a hair's change from one sample to the next.
        val gains = out.indices.filter { abs(sound[it]) > 0.005f }.map { out[it] / sound[it] }
        assertTrue(gains.zipWithNext { a, b -> abs(b - a) }.fold(0f, ::max) < 0.05f)
    }

    @Test fun silenceStaysSilent() {
        assertArrayEquals(FloatArray(3), RecordingLevel(FloatArray(0), rate).apply(FloatArray(3)), 0f)
        assertEquals(0f, peak(RecordingLevel(FloatArray(48_000), rate).apply(FloatArray(9_600))), 0f)
    }
}
