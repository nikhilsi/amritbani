package com.omspark.amritbani.ui.library

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.PlayCircle
import androidx.compose.material.icons.filled.Replay
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import com.omspark.amritbani.data.BaniSet
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.ActionLabel
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.BaniName
import com.omspark.amritbani.ui.CardDivider
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.CardRow
import com.omspark.amritbani.ui.CardSection
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.tr
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** The banis in a set, in order, with Play all, as iOS's SetView. The set remembers its own place. */
@Composable
fun SetScreen(set: BaniSet) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    val playback = app.playback
    val recordings = app.recordings
    val scope = rememberCoroutineScope()
    var starting by remember { mutableStateOf(false) }

    val isLoaded = playback.setKey == set.key
    val now = playback.now
    /** The banis with a recording at the length now chosen. */
    val playable = PlaybackLogic.playlist(set.banis, app.settings.traditionLength.key, emptyMap(), recordings.tracks).map { it.bani }
    /** Where Continue picks up. */
    val next = playback.places.set(set.key)?.let { PlaybackLogic.continueIndex(it.baniId, set.banis, playable) }?.let { playable[it.index] }

    /** Play the whole set, from its saved place or from the top, and open its player. */
    fun play(fromPlace: Boolean) {
        if (starting) return            // a second tap while the timings are read
        starting = true
        if (isLoaded) playback.saveNow()            // Continue goes on from where it is now, not from the last save
        scope.launch {
            val items = withContext(Dispatchers.IO) { recordings.playlist(set) }
            starting = false
            if (items.isEmpty()) return@launch
            val place = if (fromPlace) playback.places.set(set.key) else null
            val point = place?.let { PlaybackLogic.continueIndex(it.baniId, set.banis, items.map { item -> item.baniId }) }
            val at = point?.index ?: 0
            var startAt = 0.0
            if (place == null || point == null) playback.places.clearSet(set.key)
            else if (point.fromPlace) startAt = PlaybackLogic.resumeTime(place.place, items[at].track.track, items[at].entries)
            playback.load(items, at, set.key, app.strings.text(set.name), app.data.audio.baseUrl, startAt, autoplay = true)
            navigator.open(Route.SetPlayer(set.key))
        }
    }

    AppScreen(tr(set.name)) { padding ->
        CardList(padding) {
            item {
                CardSection {
                    if (playable.isEmpty()) CardRow { Text(tr("No recording at this length"), color = theme.secondaryTextColor, style = Type.body) }
                    else if (isLoaded && playback.isPlaying && now != null) {
                        ActionRow(Icons.AutoMirrored.Filled.VolumeUp, tr("Playing: %@", now.title)) { navigator.open(Route.SetPlayer(set.key)) }
                    } else if (next != null) {
                        ActionRow(Icons.Filled.PlayCircle, tr("Continue: %@", recordings.name(next))) { play(fromPlace = true) }
                        CardDivider()
                        ActionRow(Icons.Filled.Replay, tr("Start over")) { play(fromPlace = false) }
                    } else ActionRow(Icons.Filled.PlayCircle, tr("Play all")) { play(fromPlace = false) }
                }
            }
            item {
                CardSection {
                    set.banis.forEachIndexed { i, bani ->
                        if (i > 0) CardDivider()
                        CardRow({ navigator.open(Route.SetPlayer(set.key, bani)) }) {
                            BaniName(app.data.baniSummary(bani), Modifier.weight(1f))
                            // The bani that's loaded, playing or paused. An icon's label is read in place of the row's text,
                            // so it names the bani too.
                            if (isLoaded && now?.baniId == bani) Icon(Icons.AutoMirrored.Filled.VolumeUp,
                                if (playback.isPlaying) tr("Playing: %@", now.title) else null, tint = theme.accentColor)
                        }
                    }
                }
            }
        }
    }
}

/** One of a card's actions, such as Play all. */
@Composable
internal fun ActionRow(icon: ImageVector, text: String, onClick: () -> Unit) = CardRow(onClick, chevron = false) { ActionLabel(icon, text) }
