package com.omspark.amritbani.ui.recordings

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.MenuBook
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.keepScreenOn
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.omspark.amritbani.TestLaunch
import com.omspark.amritbani.data.TimingEntry
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.logic.ReaderItem
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.Gear
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.reader.GurbaniLine
import com.omspark.amritbani.ui.reader.LineActions
import com.omspark.amritbani.ui.reader.LineMark
import com.omspark.amritbani.ui.reader.PlayerBar
import com.omspark.amritbani.ui.reader.PlayerBarState
import com.omspark.amritbani.ui.reader.ReadingOptions
import com.omspark.amritbani.ui.reader.ReadingOptionsSheet
import com.omspark.amritbani.ui.reader.VoiceChoice
import com.omspark.amritbani.ui.reader.center
import com.omspark.amritbani.ui.tr
import kotlinx.coroutines.flow.collectLatest

/** What's read before the screen shows: the shabad's lines, the recording's title for the lock screen, and its timing. */
private class Shown(val items: List<ReaderItem>, val title: String, val timing: List<TimingEntry>)

/**
 * A recording of a shabad, on a screen of its own (#804), as iOS's RecordingView: all the shabad's lines together, the
 * player at the bottom, the line and word being sung lit. Not on the ang: one shabad in five runs over two angs, and
 * kirtan goes back to the rahao after every verse, so the page would turn back and forth.
 *
 * [autoplay]: plays as it opens, from a card or the list. Not right after recording, with the kirtan still going on.
 */
@Composable
fun RecordingScreen(track: Int, autoplay: Boolean) {
    val app = LocalApp.current
    val navigator = LocalNavigator.current
    val playback = app.playback
    val settings = app.settings
    val found = app.family.recording(track)
    if (found == null) {
        // Removed, from its menu here or from My recordings: this screen goes too.
        LifecycleResumeEffect(Unit) {
            navigator.back()
            onPauseOrDispose {}
        }
        return
    }
    val r by rememberUpdatedState(found)
    val line = found.shabad?.line ?: return

    val shown by loaded(track, found.pending, app.strings) {
        Shown(ReaderLogic.items(app.data.shabad(line)?.lines.orEmpty()), app.recordings.title(found), app.family.timing(track))
    }
    val items = shown?.items.orEmpty()
    fun isLoaded() = playback.now?.track?.track == track
    var options by remember { mutableStateOf(false) }

    fun play(at: Double) {
        val now = shown ?: return
        playback.load(app.family.track(r), "", now.timing, 0, now.title, at, autoplay = true)
    }

    /** A tapped line plays from the first place it's sung. */
    fun playFrom(row: Int) {
        if (isLoaded()) playback.playRow(row)
        else PlaybackLogic.startTime(row, shown?.timing.orEmpty())?.let(::play)
    }

    var opened by rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(shown != null) {
        if (shown == null || opened) return@LaunchedEffect
        opened = true
        val from = TestLaunch.play
        TestLaunch.play = null
        if (from != null) play(from) else if (autoplay && !(isLoaded() && playback.isPlaying)) play(0.0)
    }

    val list = rememberLazyListState()
    LaunchedEffect(items) {
        // The page follows the line being sung. While nothing's lit it stays, and turning Follow back on goes to the line.
        snapshotFlow { if (settings.followAlong && isLoaded() && playback.litRow != null) playback.playingRow else null }
            .collectLatest { row -> if (row != null) list.center(1 + row) }             // after the heading
    }

    AppScreen(
        app.recordings.place(found) ?: "", Gear.Options { options = true }, ready = shown != null,
        bottomBar = {
            Column(if (isLoaded() && playback.isPlaying) Modifier.keepScreenOn() else Modifier) {
                PlayerBar(PlayerBarState(isLoaded(), VoiceChoice(found.voiceId, found.name), voices = emptyList(), onChooseVoice = {},
                    onPlay = { play(0.0) }, startOverLabel = "", onStartOver = {}, timed = found.isTimed))
            }
        },
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.TopCenter) {
            LazyColumn(Modifier.widthIn(max = 720.dp).fillMaxSize().testTag("reader"), list,
                contentPadding = PaddingValues(start = 20.dp, end = 20.dp, bottom = 24.dp)) {
                item("name") { Heading(found) }
                items(items, key = { it.id }) { item ->
                    val lit = settings.followAlong && isLoaded() && playback.litRow == item.id
                    GurbaniLine(item, LineActions(placeOf(item.line.id), if (found.isTimed) ({ playFrom(item.id) }) else null),
                        mark = if (lit) LineMark.LIT else LineMark.NONE, litWord = { playback.litWord })
                }
                item("open") { OpenPage(line) }
            }
        }
    }
    if (options) ReadingOptionsSheet(ReadingOptions(items.map { it.line })) { options = false }
}

/** Where a line is, on a shared card, as its page says it. */
@Composable
private fun placeOf(line: Int): String {
    val place = LocalApp.current.data.index.locate(line) ?: return ""
    return tr(if (place.source == "G") "Sri Guru Granth Sahib Ji, Ang %@" else "Dasam Granth, page %@", place.page)
}

/** The name, how long it is, its menu, and how its lines are coming along. */
@Composable
private fun Heading(r: FamilyVoices.Recording) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    Column(Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 4.dp), Arrangement.spacedBy(12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Spacer(Modifier.size(48.dp))                        // balances the menu, so the name is in the middle
            Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
                Text(r.name, color = theme.primaryTextColor, style = Type.title, textAlign = TextAlign.Center)
                Text(recordingLength(r.duration), color = theme.secondaryTextColor, style = Type.subheadline)
                recordingStatus(r)?.let { Text(it, color = theme.secondaryTextColor, style = Type.subheadline, textAlign = TextAlign.Center) }
            }
            RecordingMenu(r)
        }
        if (r.pending && app.hasSpeech && app.model.state != KirtanModelStore.State.Ready) {
            Box(Modifier.clip(RoundedCornerShape(12.dp)).background(theme.cardBackgroundColor).padding(14.dp)) { LinesDownload() }
        }
    }
}

/** The way to the shabad's own page. */
@Composable
private fun OpenPage(line: Int) {
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    val place = LocalApp.current.data.index.locate(line) ?: return
    Box(Modifier.fillMaxWidth().padding(top = 24.dp), contentAlignment = Alignment.Center) {
        TextButton({ navigator.open(Route.Page(place.source, place.page, line)) }) {
            Icon(Icons.AutoMirrored.Outlined.MenuBook, null, Modifier.size(20.dp), tint = theme.accentColor)
            Text(tr(if (place.source == "G") "Open Ang %@" else "Open page %@", place.page), Modifier.padding(start = 8.dp),
                color = theme.accentColor, style = Type.subheadline, fontWeight = FontWeight.Medium)
        }
    }
}
