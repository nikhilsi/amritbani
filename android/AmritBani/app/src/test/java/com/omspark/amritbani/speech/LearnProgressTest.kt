package com.omspark.amritbani.speech

import com.omspark.amritbani.speech.LearnProgress.Entry
import com.omspark.amritbani.speech.LearnProgress.Status
import org.junit.Assert.assertEquals
import org.junit.Test

class LearnProgressTest {
    private val rows = listOf(2, 5, 6, 9)

    @Test fun aLessonOpensWhereTheLastOneStopped() {
        assertEquals(0, LearnProgress.startIndex(null, rows))
        assertEquals("again until it's learned", 1, LearnProgress.startIndex(Entry(5), rows))
        assertEquals("then the one after it", 2, LearnProgress.startIndex(Entry(5, setOf(5)), rows))
        assertEquals("a row this voice doesn't have: the next", 3, LearnProgress.startIndex(Entry(7, setOf(7)), rows))
        assertEquals("after the last, the first not learned", 1, LearnProgress.startIndex(Entry(9, setOf(2, 9)), rows))
        assertEquals("all learned: from the top", 0, LearnProgress.startIndex(Entry(9, rows.toSet()), rows))
        assertEquals("past the end", 0, LearnProgress.startIndex(Entry(12), rows))
    }

    @Test fun theLabelFollowsTheRowsALessonHas() {
        assertEquals(Status.NEW, LearnProgress.status(null, rows))
        assertEquals(Status.LEARNING, LearnProgress.status(Entry(2), rows))
        assertEquals(Status.LEARNED, LearnProgress.status(Entry(9, rows.toSet() + 40), rows))
        assertEquals(Status.LEARNING, LearnProgress.status(Entry(9, setOf(2, 5, 6)), rows))
    }
}
