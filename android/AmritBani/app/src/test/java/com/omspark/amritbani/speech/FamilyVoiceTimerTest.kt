package com.omspark.amritbani.speech

import kotlin.coroutines.cancellation.CancellationException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

/** A recording whose samples are their own numbers, so a stand-in model can tell where a window starts. */
class CountingSource(override val duration: Double, private val samples: Int = (duration * 16_000).toInt()) : SampleSource {
    private var at = 0
    override fun read(): FloatArray? {
        if (at >= samples) return null
        val piece = FloatArray(minOf(70_001, samples - at)) { (at + it).toFloat() }
        at += piece.size
        return piece
    }
}

/** Stands in for the model: hears the words that start in the window it's given, timed from the window's start. */
class FakeModel(private val words: List<HeardWord>) : Hears {
    /** Each window's start and length in seconds. */
    val windows = mutableListOf<Pair<Double, Double>>()

    override fun words(samples: FloatArray): List<HeardWord> {
        val start = samples[0] / 16_000.0
        val length = samples.size / 16_000.0
        windows += start to length
        return words.filter { it.start >= start && it.start < start + length }
            .map { HeardWord(it.text, it.start - start, it.end - start) }
    }
}

/** The hearing loop: which windows the model gets, and which words are kept. iOS has no test of its own for it. */
class FamilyVoiceTimerTest {
    /** One word at every half second. */
    private fun words(duration: Double) = (0 until (duration * 2).toInt()).map { HeardWord("w$it", it / 2.0, it / 2.0 + 0.4) }

    private fun hear(duration: Double, samples: Int = (duration * 16_000).toInt()): Pair<List<HeardWord>, FakeModel> {
        val model = FakeModel(words(duration))
        return FamilyVoiceTimer.hear(CountingSource(duration, samples), model) to model
    }

    @Test fun aWindowEvery25SecondsAndEachWordOnce() {
        // A length just past a window's end, one ending on it, a short one, and one 2.5 to 5 seconds past a hop.
        for (duration in listOf(10.0, 25.0, 30.0, 31.0, 50.0, 53.5, 55.0, 80.0, 307.5)) {
            val (heard, model) = hear(duration)
            assertEquals("$duration s", words(duration).map { it.text }, heard.map { it.text })
            for ((want, got) in words(duration).zip(heard)) assertEquals(want.start, got.start, 1e-9)
            val starts = generateSequence(0.0) { it + 25 }.takeWhile { it < duration }.toList()
            assertEquals("$duration s", starts, model.windows.map { it.first })
            assertEquals("$duration s", starts.map { minOf(30.0, duration - it) }, model.windows.map { it.second })
        }
    }

    @Test fun aWordInAnOverlapComesFromTheWindowWhereItsFurtherFromTheEdge() {
        // Windows at 0 and 25 s: the first gives words up to 27.5 s, the second from there.
        val timesHeard = mutableListOf<Double>()
        val model = Hears { samples ->
            val start = samples[0] / 16_000.0
            timesHeard += start
            listOf(27.49, 27.5).map { HeardWord("from $start", it - start, it - start + 0.2) }
        }
        val heard = FamilyVoiceTimer.hear(CountingSource(50.0), model)
        assertEquals(listOf(0.0, 25.0), timesHeard)
        assertEquals(listOf("from 0.0" to 27.49, "from 25.0" to 27.5), heard.map { it.text to it.start })
    }

    @Test fun aFileShorterOrLongerThanItSaysIsFine() {
        val (short, shortModel) = hear(60.0, samples = 40 * 16_000)
        assertEquals(listOf(0.0 to 30.0, 25.0 to 15.0), shortModel.windows)
        // The second window isn't the last by the file's length, so it keeps words to 27.5 s of it: all it has.
        assertEquals(words(40.0).map { it.text }, short.map { it.text })
        val (empty, emptyModel) = hear(20.0, samples = 0)
        assertEquals(0, empty.size + emptyModel.windows.size)
        val (_, longModel) = hear(26.0, samples = 56 * 16_000)
        assertEquals(listOf(0.0 to 30.0, 25.0 to 30.0), longModel.windows)
    }

    @Test fun cancellingStopsBeforeTheNextWindow() {
        val model = FakeModel(emptyList())
        assertThrows(CancellationException::class.java) {
            FamilyVoiceTimer.time(CountingSource(300.0), emptyList(), model) {
                if (model.windows.size == 3) throw CancellationException("closed")
            }
        }
        assertEquals(3, model.windows.size)
    }
}
