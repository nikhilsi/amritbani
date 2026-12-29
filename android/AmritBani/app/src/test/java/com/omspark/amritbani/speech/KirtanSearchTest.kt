package com.omspark.amritbani.speech

import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Find by listening: the sound keys and the search must match the Python ones the Mac trials measured, on 40 saved
 * kirtan-model transcripts, as iOS's KirtanSearchTests checks.
 */
class KirtanSearchTest {
    private class Case(val clip: String, val words: List<String>, val keys: List<String>, val top: List<List<Double>>)

    private val cases = Fixtures.read("kirtan-search.json").list("cases").map { it.jsonObject }.map { c ->
        Case(c.getValue("clip").text, c.getValue("words").texts, c.getValue("keys").texts, c.list("top").map { it.numbers })
    }

    @Test fun soundKeysMatchThePython() {
        assertEquals(40, cases.size)
        for (c in cases) assertEquals("${c.clip}: keys differ", c.keys, KirtanSearch.heardKeys(c.words))
        // A few words by hand, from Japji Sahib and the trials.
        assertEquals("mero", SoundKey.key("ਮੇਰੋ"))
        assertEquals("sumdara", SoundKey.key("ਸੁੰਦਰ"))
        assertEquals("om", SoundKey.key("ੴ"))
        assertEquals("a doubled letter squeezes to one", "sacu", SoundKey.key("सच्चु"))
    }

    @Test fun searchMatchesThePython() {
        val before = usedMemory()
        val t0 = System.nanoTime()
        val search = KirtanSearch.load(Fixtures.appData("kirtan.bin").inputStream())
        val t1 = System.nanoTime()
        val kept = usedMemory() - before
        val t2 = System.nanoTime()
        for (c in cases) {
            val got = search.find(c.keys)
            assertEquals("${c.clip}: top three differ", c.top.map { it[0].toInt() }, got.map { it.shabad })
            for ((g, want) in got.zip(c.top)) assertEquals("${c.clip}: shabad ${g.shabad}'s score differs", want[1], g.score, 1e-6)
        }
        val each = (System.nanoTime() - t2) / 1e6 / cases.size
        println("[kirtan] load %.2f s, %.1f MB kept, %.1f ms a search".format((t1 - t0) / 1e9, kept / 1e6, each))
        assertTrue("the search keeps ${kept / 1_000_000} MB", kept < 40_000_000)
    }

    /** The heap in use after a clean-up. */
    private fun usedMemory(): Long {
        repeat(3) { System.gc(); Thread.sleep(50) }
        return Runtime.getRuntime().run { totalMemory() - freeMemory() }
    }

    @Test fun leadAndTooLittleHeard() {
        val a = KirtanSearch.Result(shabad = 1, score = 0.7, lineId = 10)
        val b = KirtanSearch.Result(shabad = 2, score = 0.55, lineId = 20)
        assertEquals(0.15, KirtanSearch.lead(listOf(a, b)), 1e-9)
        assertEquals(0.7, KirtanSearch.lead(listOf(a)), 1e-9)
        assertEquals(0.0, KirtanSearch.lead(emptyList()), 0.0)
        assertEquals("a held word counts twice at most", 2, KirtanSearch.heardKeys(listOf("ਹਰਿ", "ਹਰਿ", "ਹਰਿ", "ਹਰਿ")).size)
    }

    @Test fun decoderJoinsPiecesIntoWords() {
        // Pieces: 0 "▁ਮੇ", 1 "ਰੋ", 2 "▁ਸੁੰ", 3 "ਦਰ"; 4 is the blank. A repeat of the frame before is the same piece.
        val vocab = listOf("\u2581ਮੇ", "ਰੋ", "\u2581ਸੁੰ", "ਦਰ")
        val words = KirtanDecoder.words(intArrayOf(4, 0, 0, 1, 4, 4, 2, 2, 4, 3, 4, 4), blank = 4, vocab = vocab, seconds = 1.2)
        assertEquals(listOf("ਮੇਰੋ", "ਸੁੰਦਰ"), words.map { it.text })
        assertEquals(0.1, words[0].start, 1e-9)
        assertEquals(0.6, words[1].start, 1e-9)
        assertEquals(1.2, words[1].end, 1e-9)
        assertEquals("only blanks: nothing heard", emptyList<HeardWord>(), KirtanDecoder.words(intArrayOf(4, 4), 4, vocab, 1.0))
        // A piece split by a blank counts twice, as CTC means it.
        assertEquals(listOf("ਮੇ", "ਮੇ"), KirtanDecoder.words(intArrayOf(0, 4, 0), 4, vocab, 1.0).map { it.text })
    }
}
