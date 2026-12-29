package com.omspark.amritbani

import android.content.Intent
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.UiDevice
import org.junit.After
import org.junit.Before
import org.junit.Rule

/**
 * What the walk-through tests share. They drive the real app on an emulator, streaming real recordings, so the
 * emulator needs the internet. Run them with: scripts/android-test.sh
 */
@OptIn(ExperimentalTestApi::class)
abstract class WalkThrough {
    @get:Rule val compose = createEmptyComposeRule()
    protected val app: AmritBaniApp = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as AmritBaniApp
    protected val device: UiDevice = UiDevice.getInstance(InstrumentationRegistry.getInstrumentation())
    protected val playback get() = app.playback
    private var scenario: ActivityScenario<MainActivity>? = null

    /** Runs on the app's own thread, where the player and the downloads live. */
    protected fun <T> onMain(act: () -> T): T {
        var out: Result<T>? = null
        InstrumentationRegistry.getInstrumentation().runOnMainSync { out = runCatching(act) }
        return out!!.getOrThrow()
    }

    /** Every test starts as a new reader does, with the welcome behind them. */
    @Before fun startFresh() = onMain {
        playback.stop()
        app.settings.prefs.edit().clear().commit()
        app.changeLanguage("en")
        app.settings.hasSeenOnboarding = true
    }

    @After fun stopPlaying() {
        onMain { playback.close(); playback.stop() }
        scenario?.close()
    }

    protected fun open(route: String? = null, vararg extras: Pair<String, String>) {
        scenario?.close()
        val intent = Intent(app, MainActivity::class.java)
        if (route != null) intent.putExtra("open", route)
        extras.forEach { (key, value) -> intent.putExtra(key, value) }
        scenario = ActivityScenario.launch(intent)
    }

    protected fun waitFor(what: String, seconds: Int = 20, condition: () -> Boolean) =
        compose.waitUntil("$what, at ${onMain { "${playback.now?.title} ${playback.time.toInt()} s, playing ${playback.isPlaying}, ${playback.problem}" }}",
            seconds * 1000L) { onMain(condition) }

    protected fun text(text: String, substring: Boolean = false): SemanticsNodeInteraction {
        compose.waitUntilAtLeastOneExists(hasText(text, substring), 15_000)
        return compose.onAllNodes(hasText(text, substring)).onFirst()
    }

    protected fun button(label: String): SemanticsNodeInteraction {
        compose.waitUntilAtLeastOneExists(hasContentDescription(label), 15_000)
        return compose.onAllNodes(hasContentDescription(label)).onFirst()
    }

    /** A line of Gurbani, by the start of its Roman letters. */
    protected fun line(roman: String): SemanticsNodeInteraction {
        compose.waitUntilAtLeastOneExists(hasContentDescription(roman, substring = true), 15_000)
        return compose.onAllNodes(hasContentDescription(roman, substring = true)).onFirst()
    }

    protected fun tag(tag: String): SemanticsNodeInteraction {
        compose.waitUntilAtLeastOneExists(hasTestTag(tag), 15_000)
        return compose.onAllNodes(hasTestTag(tag)).onFirst()
    }

    protected fun tapPlay() { tag("player.play").performClick() }

    /** Scrolls the screen's list to a text and taps it. */
    protected fun tapInList(text: String) {
        compose.waitUntilAtLeastOneExists(hasScrollAction(), 15_000)
        compose.onAllNodes(hasScrollAction()).onFirst().performScrollToNode(hasText(text))
        text(text).performScrollTo().performClick()
    }
}
