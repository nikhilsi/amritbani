package com.omspark.amritbani.ui.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.PlayCircle
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.Mic
import androidx.compose.material3.Icon
import androidx.compose.material3.SwipeToDismissBox
import androidx.compose.material3.SwipeToDismissBoxState
import androidx.compose.material3.SwipeToDismissBoxValue
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.data.DataService
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.CardRow
import com.omspark.amritbani.ui.LineRow
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.Segments
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.cardItems
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.recordings.RecordingMenu
import com.omspark.amritbani.ui.recordings.recordingLength
import com.omspark.amritbani.ui.recordings.recordingStatus
import com.omspark.amritbani.ui.recordings.recordingTitle
import com.omspark.amritbani.ui.tr
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** The two halves of what's behind the heart. */
enum class Kept { FAVORITES, RECORDINGS }

/**
 * What the listener has kept, behind the heart, as iOS's FavoritesView: favorite lines, and the recordings they made
 * (#804). Home's My recordings row opens it on the recordings.
 */
@Composable
fun FavoritesScreen(start: Kept) {
    val app = LocalApp.current
    var side by rememberSaveable { mutableStateOf(start) }
    AppScreen(tr(if (side == Kept.FAVORITES) "Favorites" else "My recordings"), heart = false) { padding ->
        Column(Modifier.fillMaxSize().padding(padding), horizontalAlignment = Alignment.CenterHorizontally) {
            // A phone too small to record has only what came from another phone, if anything.
            if (app.hasSpeech || app.family.recordings.isNotEmpty() || side == Kept.RECORDINGS) {
                Segments(listOf(Kept.FAVORITES to tr("Favorites"), Kept.RECORDINGS to tr("My recordings")), side,
                    Modifier.widthIn(max = 720.dp).padding(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 12.dp)) { side = it }
            }
            if (side == Kept.FAVORITES) Favorites() else MyRecordings()
        }
    }
}

/** Favorite lines, the newest first. A line opens in its page. Swipe one away to remove it. */
@Composable
private fun Favorites() {
    val app = LocalApp.current
    // Only lines still in the data. The ones only a bani has aren't in the index.
    val lines = app.settings.favoriteLines.filter { it >= DataService.BANI_ONLY_BASE || app.data.index.locate(it) != null }
    if (lines.isEmpty()) Nothing(Icons.Outlined.FavoriteBorder, tr("No favorites yet"), tr("Touch and hold any line. Then tap Add to Favorites."))
    else CardList(PaddingValues()) { cardItems(lines, key = { it }) { FavoriteRow(it) } }
}

/** Nothing kept yet, and how to start. */
@Composable
private fun Nothing(icon: ImageVector, title: String, how: String) {
    val theme = LocalAppTheme.current
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(40.dp),
        Arrangement.spacedBy(14.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) {
        Icon(icon, null, Modifier.size(44.dp), tint = theme.secondaryTextColor)
        Text(title, color = theme.primaryTextColor, style = Type.headline, textAlign = TextAlign.Center)
        Text(how, color = theme.secondaryTextColor, style = Type.subheadline, textAlign = TextAlign.Center)
    }
}

/** The recordings made here, the newest first, banis and shabads together. */
@Composable
private fun MyRecordings() {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val recordings = app.family.recordings.sortedByDescending { it.added }
    if (recordings.isEmpty()) return Nothing(Icons.Outlined.Mic, tr("No recordings yet"), tr("In Find by listening, tap Record next to the shabad."))
    CardList(PaddingValues()) {
        cardItems(recordings, key = { it.track }) { RecordingRow(it) }
        item {
            Text(tr("Your recordings stay on this %@. Share one to keep a copy.", deviceName()), Modifier.padding(horizontal = 16.dp, vertical = 8.dp),
                color = theme.secondaryTextColor, style = Type.footnote)
        }
    }
}

/** A tap plays it: a shabad's on its own screen, a bani's in the bani, in that voice. */
@Composable
private fun RecordingRow(r: FamilyVoices.Recording) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    val scope = rememberCoroutineScope()
    fun open() {
        if (r.shabad != null) return navigator.open(Route.Recording(r.track, play = true))
        scope.launch {
            playBani(app, r)
            navigator.open(Route.Bani(r.bani))
        }
    }
    Row(verticalAlignment = Alignment.CenterVertically) {
        CardRow(::open, Modifier.weight(1f).testTag("recordings.row"), chevron = false, clickLabel = tr("Play")) {
            Icon(Icons.Filled.PlayCircle, null, Modifier.size(36.dp), tint = theme.accentColor)
            Column(Modifier.weight(1f).padding(start = 12.dp), Arrangement.spacedBy(2.dp)) {
                Text(r.name, color = theme.primaryTextColor, style = Type.headline)
                // Two lines at most, on purpose: opening it shows the whole shabad.
                Text(recordingTitle(r), color = theme.secondaryTextColor, style = Type.footnote, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Text(listOfNotNull(app.recordings.place(r), recordingLength(r.duration)).joinToString(", "), color = theme.secondaryTextColor, style = Type.footnote)
                recordingStatus(r)?.let { Text(it, color = theme.secondaryTextColor, style = Type.footnote) }
            }
        }
        RecordingMenu(r)
    }
}

/** Plays a bani's recording from the bani's saved place, as Play on its own screen does. One already playing goes on. */
private suspend fun playBani(app: AmritBaniApp, r: FamilyVoices.Recording) {
    val playback = app.playback
    val timing = withContext(Dispatchers.IO) { app.recordings.timing(r.track) }
    if (playback.now?.track?.track == r.track && playback.setKey == null) {
        if (!playback.isPlaying) playback.play()
    } else {
        if (playback.now?.baniId == r.bani) playback.saveNow()          // from where it is now, not 5 seconds ago
        val startAt = playback.places.bani(r.bani)?.let { PlaybackLogic.resumeTime(it, r.track, timing) } ?: 0.0
        playback.load(app.family.track(r), app.data.audio.baseUrl, timing, r.bani, app.recordings.name(r.bani), startAt, autoplay = true)
    }
    app.settings.choose(r.voiceId, r.bani.toString())                   // after, so the player has it already
}

@Composable
private fun FavoriteRow(line: Int) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    val removeLabel = tr("Remove from Favorites")
    fun remove() { app.settings.favoriteLines -= line }
    // A line only in a bani (a heading BaniDB keeps outside the books) is shown but doesn't open.
    val open = app.data.index.locate(line)?.let { place -> { navigator.open(Route.Page(place.source, place.page, line)) } }

    // Removed past half the row or with a quick flick, not by a small slip. Not saved: a line added again starts in its place.
    val swipe = remember { SwipeToDismissBoxState(SwipeToDismissBoxValue.Settled) { width -> width / 2 } }
    SwipeToDismissBox(
        swipe, enableDismissFromStartToEnd = false, onDismiss = { remove() },
        backgroundContent = {
            if (swipe.dismissDirection == SwipeToDismissBoxValue.EndToStart) {
                Box(Modifier.fillMaxSize().background(theme.slippedColor).padding(horizontal = 20.dp), Alignment.CenterEnd) {
                    Icon(Icons.Outlined.Delete, null, tint = theme.backgroundColor)
                }
            }
        },
    ) {
        CardRow(open, Modifier.background(theme.cardBackgroundColor).semantics(mergeDescendants = true) {
            customActions = listOf(CustomAccessibilityAction(removeLabel) { remove(); true })
        }) { LineRow(line, Modifier.weight(1f)) }
    }
}
