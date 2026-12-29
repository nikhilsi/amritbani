package com.omspark.amritbani.ui.reader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.data.BaniSet
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.ui.LocalApp
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.withIndex
import kotlinx.coroutines.launch

/**
 * A set's player: the bani playing in the set, with the reader and the player bar. When the set moves on to its next
 * bani, this follows, unless Follow is off for reading ahead. [startBani] is one chosen in the set's list.
 */
@Composable
fun SetPlayerScreen(set: BaniSet, startBani: Int?) {
    val app = LocalApp.current
    val playback = app.playback
    var shown by rememberSaveable { mutableIntStateOf(startBani ?: firstShown(app, set)) }
    /** After the set has ended, Play plays the bani chosen in the list. Once: coming back isn't choosing it again. */
    var chosen by rememberSaveable { mutableStateOf(startBani != null) }
    /** The set moved to another bani while a family recording or a lesson was open over this one. */
    var missedMove by remember { mutableStateOf(false) }
    /** The bani playing, and the moves made by hand, when this screen last looked. */
    var seenBani by rememberSaveable { mutableStateOf(playback.now?.baniId) }
    var seenJumps by rememberSaveable { mutableIntStateOf(playback.jumps) }
    val options = remember { mutableStateOf<ReadingOptions?>(null) }

    /** Goes to the bani of this set that's playing. Not under an open recording or lesson: that would close it. */
    fun showPlaying() {
        val bani = playback.now?.baniId ?: return
        if (playback.setKey != set.key || bani !in set.banis) return
        if (playback.isHeld) missedMove = true else shown = bani
    }

    LaunchedEffect(Unit) {
        if (chosen && playback.setKey == set.key && playback.now?.baniId == shown) playback.keepPlace()
        chosen = false
        // The set moved on, here or while another screen was open, or Follow was turned back on.
        launch {
            snapshotFlow { playback.now?.baniId to app.settings.followAlong }.withIndex().collect { (n, now) ->
                val (bani, follow) = now
                if (follow && (n > 0 || bani != seenBani)) showPlaying()
                seenBani = bani
            }
        }
        // Next, Previous or the lock screen moved it: follow even with Follow off.
        launch {
            snapshotFlow { playback.jumps }.collect {
                if (it != seenJumps) showPlaying()
                seenJumps = it
            }
        }
        // A recording or lesson closed: catch up, only if the set moved on meanwhile and is still playing.
        launch {
            snapshotFlow { playback.isHeld }.drop(1).collect { held ->
                if (!held && missedMove) {
                    missedMove = false
                    if (playback.isPlaying) showPlaying()
                }
            }
        }
    }

    key(shown) { BaniReaderScreen(shown, set, options) }
    options.value?.let { ReadingOptionsSheet(it) { options.value = null } }
}

/** The bani playing, else the saved one, or the next with a recording when that one has none at this length. */
private fun firstShown(app: AmritBaniApp, set: BaniSet): Int {
    val playback = app.playback
    if (playback.setKey == set.key) playback.now?.let { return it.baniId }
    val saved = playback.places.set(set.key)?.baniId ?: return set.banis.first()
    val playable = PlaybackLogic.playlist(set.banis, app.settings.traditionLength.key, emptyMap(), app.recordings.tracks).map { it.bani }
    return PlaybackLogic.continueIndex(saved, set.banis, playable)?.let { playable[it.index] } ?: saved
}
