package com.omspark.amritbani.speech

import com.omspark.amritbani.speech.LearnScorer.Mark
import com.omspark.amritbani.speech.LearnScorer.Tip
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * Learn: the strict alignment must give what the Mac trial's Python gave (40 takes of Japji Sahib by a second Khalis
 * reciter, every fourth with a planted skipped word), and the marks and tips follow GitaVani's order, as iOS's
 * LearnScorerTests checks.
 */
class LearnScorerTest {
    @Test fun strictAlignmentMatchesThePython() {
        val cases = Fixtures.read("learn-scoring.json").list("cases").map { it.jsonObject }
        assertEquals(40, cases.size)
        for ((n, c) in cases.withIndex()) {
            val got = LearnScorer.costs(LearnScorer.keys(c.getValue("words").texts), c.getValue("heard").texts.map { it.toByteArray() })
            val costs = c.list("costs").map { it.orNull { cost -> cost.number } }
            assertEquals("case $n", costs.size, got.size)
            for ((k, want) in costs.withIndex()) {
                if (want == null) {
                    assertNull("case $n word $k", got[k])
                } else {
                    assertNotNull("case $n word $k", got[k])
                    assertEquals("case $n word $k", want, got[k]!!, 1e-9)
                }
            }
        }
    }

    private val line = listOf("sat", "naam", "karataa", "purakh")

    private fun score(heard: String, notChecked: Set<Int> = emptySet()): LearnScorer.Score {
        val words = heard.split(' ').filter { it.isNotEmpty() }.mapIndexed { k, w -> HeardWord(w, k.toDouble(), k + 0.5) }
        return LearnScorer.score(line, words, notChecked)
    }

    @Test fun marksAndTips() {
        // All heard: all right.
        var r = score("sat naam karataa purakh")
        assertEquals(List(4) { Mark.Right }, r.marks)
        assertEquals(Tip.AllRight, r.tip)
        // One left out: skipped, named.
        r = score("sat karataa purakh")
        assertEquals(Mark.Skipped, r.marks[1])
        assertEquals(Tip.Skipped(1), r.tip)
        // One said wrong: slipped.
        r = score("sat naam bolo purakh")
        assertEquals(Mark.Slipped, r.marks[2])
        assertEquals(Tip.Slipped(2), r.tip)
        // Stopped after two words: ended early, not a list of skipped words.
        assertEquals(Tip.EndedEarly, score("sat naam").tip)
        // A word the model can't hear in the voice never counts against the learner.
        r = score("sat bolo karataa purakh", notChecked = setOf(1))
        assertEquals(Mark.NotChecked, r.marks[1])
        assertEquals(Tip.AllRight, r.tip)
        // Nothing heard at all: its own tip, never "all right".
        r = score("")
        assertEquals(List(4) { Mark.Skipped }, r.marks)
        assertEquals(Tip.NothingHeard, r.tip)
        assertEquals(Tip.NothingHeard, score("", notChecked = setOf(0, 1, 2, 3)).tip)
        // No word can be checked: never "all right", so a take from memory can't mark it learned.
        assertEquals(Tip.CantCheck, score("bolo bolo", notChecked = setOf(0, 1, 2, 3)).tip)
        // A slip before a short take's end is named first; "didn't finish" only when nothing else is wrong.
        assertEquals(Tip.Slipped(0), score("bolo naam").tip)
        // One word missing at the end is named.
        assertEquals(Tip.Skipped(3), score("sat naam karataa").tip)
    }

    @Test fun wordsTheVoicesOwnLineMissesAreNotChecked() {
        val reference = listOf("sat", "bolo", "karataa").mapIndexed { k, w -> HeardWord(w, k.toDouble(), k + 0.5) }
        assertEquals(setOf(1, 3), LearnScorer.notChecked(line, reference))
        assertEquals(setOf(0, 1, 2, 3), LearnScorer.notChecked(line, emptyList()))
    }

    @Test fun firstLetters() {
        assertEquals("ਸ ਨ ਕ ਪ", LearnScorer.firstLetters("ਸਤਿ ਨਾਮੁ ਕਰਤਾ ਪੁਰਖੁ ॥"))
        // Dasam Granth line 75906 has a space before a vowel sign: still one word, as on the iPhone.
        assertEquals("ਨ ਸ ਸ", LearnScorer.firstLetters("ਨਾਸੇ ਸ ੁਬ੍ਰਿਤ ਸੁਬਾਸੇ"))
    }
}
