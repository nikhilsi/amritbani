package com.omspark.amritbani

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeLeft
import androidx.compose.ui.test.swipeUp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Finding, reading and keeping lines, and the settings that change how they look. */
class ReadingTest : WalkThrough() {
    @Test fun searchFindsALineAndOpensItsAng() {
        open()
        text("First letters", substring = true).performClick()
        compose.waitUntil(5000) { compose.onAllNodes(hasSetTextAction()).fetchSemanticsNodes().isNotEmpty() }
        compose.onNode(hasSetTextAction()).performTextInput("ssnhjslv")
        line("sochai soch na h").performClick()
        text("Ang 1").assertIsDisplayed()
        // The house clears the search.
        button("Home").performClick()
        text("Morning").assertIsDisplayed()
        assertTrue(compose.onAllNodes(hasSetTextAction()).fetchSemanticsNodes().isEmpty())
    }

    @Test fun searchInEnglishAndNoResults() {
        open()
        text("First letters", substring = true).performClick()
        text("English").performClick()
        compose.onNode(hasSetTextAction()).performTextInput("true in the prime")
        line("aadh sach jugaadh sach").assertIsDisplayed()
        compose.onNode(hasSetTextAction()).performTextReplacement("zzzzqq")
        text("No lines found").assertIsDisplayed()
        device.pressBack()
    }

    /** A search with very many results stops at 200 lines and says so at the end of the list. */
    @Test fun aLongResultListSaysItStops() {
        val note = "Showing the first 200 lines. Type more to see fewer."
        open()
        text("First letters", substring = true).performClick()
        compose.onNode(hasSetTextAction()).performTextInput("ssnh")
        line("sochai soch na h")
        compose.onNode(hasScrollToNodeAction()).performScrollToIndex(3)
        compose.onNodeWithText(note).assertDoesNotExist()
        compose.onNode(hasSetTextAction()).performTextReplacement("s")
        compose.waitUntil(5000) { runCatching { compose.onNode(hasScrollToNodeAction()).performScrollToNode(hasText(note)) }.isSuccess }
        text(note).assertIsDisplayed()
        device.pressBack()
    }

    @Test fun goToTakesOnlyRealAngs() {
        open("raags")
        text("Go to an ang").performClick()
        val field = compose.onNode(hasSetTextAction())
        text("Open").assertIsNotEnabled()
        field.performTextInput("1431")
        text("Open").assertIsNotEnabled()
        field.performTextReplacement("1430")
        text("Open").assertIsEnabled().performClick()
        text("Ang 1430").assertIsDisplayed()
    }

    @Test fun aSwipeTurnsTheAng() {
        open("page:G:100")
        text("Ang 100").assertIsDisplayed()
        tag("reader").performTouchInput { swipeLeft() }
        text("Ang 101").assertIsDisplayed()
    }

    /** Reading with nothing playing, then a look at another screen: the page is where it was. */
    @Test fun aPageStaysWhereItWasBehindAnotherScreen() {
        for (route in listOf("bani:2", "page:G:81")) {
            open(route)
            compose.waitUntil(15_000) { compose.onAllNodes(hasTestTag("gurbani.line")).fetchSemanticsNodes().size > 2 }
            repeat(3) { tag("reader").performTouchInput { swipeUp() } }
            compose.waitForIdle()
            /** The first line in view, and where it is. One kept just out of view doesn't count. */
            fun first() = compose.onAllNodes(hasTestTag("gurbani.line")).fetchSemanticsNodes().first { it.boundsInRoot.height > 0 }
                .let { it.config[SemanticsProperties.ContentDescription].first() to it.positionInRoot.y }
            val before = first()
            button("Favorites").performClick()
            text("No favorites yet").assertIsDisplayed()
            button("Back").performClick()
            compose.waitUntil(15_000) { compose.onAllNodes(hasTestTag("gurbani.line")).fetchSemanticsNodes().size > 2 }
            compose.waitForIdle()
            assertEquals(route, before, first())
        }
    }

    @Test fun aLineIsKeptInFavoritesAndTakenOut() {
        open("bani:2")
        line("aadh sach jugaadh sach").performTouchInput { longClick() }
        text("Add to Favorites").performClick()
        button("Favorites").performClick()
        line("aadh sach jugaadh sach").assertIsDisplayed()
        assertEquals(1, onMain { app.settings.favoriteLines.size })
        onMain { app.settings.favoriteLines = emptyList() }
        text("No favorites yet").assertIsDisplayed()
    }

    @Test fun theLengthChangesTheText() {
        open("bani:21")
        text("Change length").performClick()
        val shorter = onMain { app.data.bani(21)!!.lines.count { it.len[0] == 1 } }
        text("Buddha Dal").performClick()
        text("Buddha Dal length · Change").assertExists()
        assertEquals("buddhaDal", onMain { app.settings.traditionLength.key })
        assertTrue(onMain { app.data.bani(21)!!.lines.count { it.len[3] == 1 } } > shorter)
    }

    @Test fun anotherLanguageChangesTheWordsAndTheLetters() {
        open("settings")
        text("हिन्दी").performClick()
        text("सेटिंग्स").assertIsDisplayed()
        onMain {
            assertTrue(app.settings.showHindi)
            assertEquals("hi", app.settings.translationLanguage)
        }
        open("bani:2")
        text("जपुजी साहिब").assertExists()
    }

    @Test fun everyScreenOpensFromHome() {
        open()
        for ((name, title) in listOf("All banis" to "Banis", "Sri Guru Granth Sahib Ji" to "Go to an ang", "Dasam Granth" to "Go to a page")) {
            tapInList(name)
            text(title).assertExists()
            button("Home").performClick()
        }
        button("Help").performClick()
        text("How AmritBani works").assertIsDisplayed()
        button("Back").performClick()
        button("Settings").performClick()
        text("Theme").assertExists()
        button("Home").performClick()
        text("Morning").assertIsDisplayed()
    }

    @Test fun theWelcomeShowsOnce() {
        onMain { app.settings.hasSeenOnboarding = false }
        open()
        while (!onMain { app.settings.hasSeenOnboarding }) {
            val next = listOf("Next", "Start reading", "Get Started", "Get started").firstOrNull { compose.onAllNodes(hasText(it)).fetchSemanticsNodes().isNotEmpty() }
            assertTrue("the welcome has a way on", next != null)
            compose.onAllNodes(hasText(next!!)).onFirst().performClick()
            compose.waitForIdle()
        }
        text("Morning").assertIsDisplayed()
    }
}
