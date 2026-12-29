package com.omspark.amritbani.ui.reader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.MutableState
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
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.TestLaunch
import com.omspark.amritbani.data.BaniSet
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.logic.ReaderItem
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.state.TraditionLength
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.Found
import com.omspark.amritbani.ui.Gear
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.TraditionLengthPicker
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.tr
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.withIndex

/**
 * A bani, top to bottom, as iOS's BaniReaderView. With a recording, the player sits at the bottom: the recited line
 * lights up, the page follows it unless Follow is off, and a tap on a line plays from there. For the four banis whose
 * length varies by tradition, it shows the length in use with a way to change it.
 *
 * [set]: opened from a set's player, so Play and a tapped line play the set from this bani. [optionsHost]: a set's
 * player keeps the Options panel itself, since it swaps this reader when the set moves on.
 */
@Composable
fun BaniReaderScreen(bani: Int, set: BaniSet? = null, optionsHost: MutableState<ReadingOptions?>? = null) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val settings = app.settings
    val playback = app.playback
    val recordings = app.recordings
    val summary = app.data.baniSummary(bani)
    val name = recordings.name(bani)
    val length = settings.traditionLength

    val read by loaded(bani, length) { Found(recordings.readerItems(bani, length)) }
    val rows = read?.it
    val items = rows?.items.orEmpty()
    /** The place in the list of each bani row shown. */
    val itemOfRow = remember(rows) { items.withIndex().mapNotNull { (i, item) -> item.baniRow?.let { it to i } }.toMap() }

    val pick = recordings.forBani(bani)
    val recording = pick?.track
    /** Without line timings nothing lights, and tap to play and Follow are hidden. */
    val timed = recording?.isTimed ?: true
    val voices = PlaybackLogic.voices(bani, length.key, recordings.tracks).map { VoiceChoice(it.voiceId, it.voice) }
    val now = playback.now
    val isLoaded = now?.baniId == bani && now.track.track == recording?.track
    val timing by loaded(recording?.track, app.family.recordings) { recording?.let { recordings.timing(it.track) } }     // ready for a tap

    var lengthPicker by remember { mutableStateOf(false) }
    var addingVoice by remember { mutableStateOf(false) }
    val ownOptions = remember { mutableStateOf<ReadingOptions?>(null) }
    val options = optionsHost ?: ownOptions

    /** Load this bani's recording and play: from a row, from the saved place, or from the top. */
    fun start(resume: Boolean, atRow: Int? = null) {
        recording ?: return
        if (playback.now?.baniId == bani) playback.saveNow()            // resume from where it is now, not 5 seconds ago
        val entries = recordings.timing(recording.track)
        val place = playback.places.bani(bani)
        val startAt = when {
            atRow != null -> PlaybackLogic.startTime(atRow, entries) ?: 0.0
            resume && place != null -> PlaybackLogic.resumeTime(place, recording.track, entries)
            else -> 0.0
        }
        val baseUrl = app.data.audio.baseUrl
        if (set != null) {
            // Play the set from this bani: its other banis follow.
            val playlist = recordings.playlist(set)
            val at = playlist.indexOfFirst { it.baniId == bani }
            if (at >= 0) return playback.load(playlist, at, set.key, app.strings.text(set.name), baseUrl, startAt, autoplay = true)
        }
        playback.load(recording, baseUrl, entries, bani, name, startAt, autoplay = true)
    }

    fun playFrom(item: ReaderItem) {
        val row = item.baniRow ?: return
        if (isLoaded) playback.playRow(row) else start(resume = false, atRow = row)
    }

    // Learn
    val lesson = rememberLesson(bani, name, items, recording, timing)

    // The Options panel follows what's on screen: lines loading, another voice, the set moving on.
    fun currentOptions() = ReadingOptions(items.map { it.line }, recording?.voiceId, voices, { settings.choose(it, bani.toString()) },
        rows?.lengthVaries == true, if (app.hasSpeech) ({ addingVoice = true }) else null)
    LaunchedEffect(bani, rows, recording?.voiceId, voices) { if (options.value != null) options.value = currentOptions() }

    val list = rememberLazyListState()
    /** Rows of the list before the first line: the heading, and the note about lengths. */
    val before = 2
    val loadedNow by rememberUpdatedState(isLoaded)
    /** The length the page was last opened at: coming back from another screen leaves the page where it was. */
    var openedAt by rememberSaveable { mutableStateOf<String?>(null) }
    /** The row playing when this page last looked: on the way back, the page moves only if the paath has. */
    var seenRow by rememberSaveable { mutableStateOf(playback.playingRow) }
    LaunchedEffect(itemOfRow) {
        if (itemOfRow.isEmpty()) return@LaunchedEffect
        if (openedAt != length.key) {
            openedAt = length.key
            // The line playing, lit or not, else the saved place. At a length without that line, the next one.
            val shown = itemOfRow.keys.sorted()
            val row = if (loadedNow) playback.playingRow else playback.places.bani(bani)?.row
            row?.let { PlaybackLogic.continueRow(it, shown) }?.let { list.center(before + itemOfRow.getValue(it), glide = false) }
        }
        TestLaunch.play?.let { seconds -> TestLaunch.play = null; start(false); playback.seek(seconds) }
        // The page follows the line playing. Turning Follow back on goes straight to it.
        snapshotFlow { if (app.settings.followAlong && loadedNow) playback.playingRow else null }.withIndex().collectLatest { (n, row) ->
            val moved = row != seenRow
            seenRow = row
            if (n == 0 && !moved) return@collectLatest
            itemOfRow[row ?: return@collectLatest]?.let { list.center(before + it) }
        }
    }

    AppScreen(
        name, Gear.Options { options.value = currentOptions() }, ready = read != null,
        bottomBar = {
            Column(if (isLoaded && playback.isPlaying) Modifier.keepScreenOn() else Modifier) {
                val elsewhere = recordings.tracks.any { it.bani == bani }       // at another length
                if (playback.isPlaying && !isLoaded) PlayingElsewhere(atTheBottom = recording == null && !elsewhere)
                if (recording != null) {
                    PlayerBar(PlayerBarState(
                        isLoaded, VoiceChoice(recording.voiceId, recording.voice), voices, { settings.choose(it, bani.toString()) },
                        fallbackNote = if (pick.fellBack) tr("%@ at %@ length", tr(recording.voice), tr(length.label)) else null,
                        continueLine = if (isLoaded) null else continueLine(app, bani, recording.track, timed, items),
                        onPlay = { start(resume = true) },
                        onResume = { if (set == null) playback.keepPlace() },       // opened on its own after its set ended: this bani
                        startOverLabel = tr("Start over"),
                        onStartOver = { playback.places.clearBani(bani); start(resume = false) },
                        timed = timed,
                        onAddFamilyVoice = if (app.hasSpeech) ({ addingVoice = true }) else null,
                        learnLabel = lesson?.label, onLearn = { lesson?.open(null) },
                    ))
                } else if (elsewhere) {
                    Text(tr("No recording at this length"), Modifier.fillMaxWidth().background(theme.cardBackgroundColor)
                        .windowInsetsPadding(WindowInsets.navigationBars).padding(12.dp), color = theme.secondaryTextColor, style = Type.footnote, textAlign = TextAlign.Center)
                }
            }
        },
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.TopCenter) {
            LazyColumn(Modifier.widthIn(max = 720.dp).fillMaxSize().testTag("reader"), list,
                contentPadding = PaddingValues(start = 10.dp, end = 10.dp, bottom = 48.dp)) {
                item("name") {
                    Heading(name, summary?.g, if (rows?.lengthVaries == true) tr("%@ length · Change", tr(length.label)) else null) { lengthPicker = true }
                }
                item("note") {
                    // Once, the first time a bani whose length varies is opened. Nothing's longer than the Buddha Dal's.
                    if (rows?.lengthVaries == true && !settings.hasSeenLengthNote && length != TraditionLength.BUDDHA_DAL) {
                        LengthNote(name, length, onChange = { settings.hasSeenLengthNote = true; lengthPicker = true }, onOk = { settings.hasSeenLengthNote = true })
                    }
                    if (rows == null) Text(tr("This bani couldn't be read."), Modifier.padding(top = 24.dp), color = theme.secondaryTextColor)
                }
                itemsIndexed(items, key = { _, item -> item.id }) { _, item ->
                    // Follow off turns off the highlight too, not only the page moving.
                    val mark = if (!settings.followAlong || !isLoaded || item.baniRow == null) LineMark.NONE
                        else if (playback.litRow == item.baniRow) LineMark.LIT
                        else if (playback.litRow == null && playback.playingRow == item.baniRow) LineMark.MARKED
                        else LineMark.NONE
                    val page = recordings.pageTitle(item.line.id)
                    GurbaniLine(item, LineActions(if (page == null) name else "$name, $page",
                        onPlay = if (recording != null && timed) ({ playFrom(item) }) else null,
                        onLearn = if (lesson != null && lesson.canStart(item)) ({ lesson.open(item.baniRow) }) else null),
                        mark = mark, litWord = { playback.litWord })
                }
            }
        }
    }

    if (optionsHost == null) ownOptions.value?.let { ReadingOptionsSheet(it) { ownOptions.value = null } }
    if (lengthPicker) LengthSheet { lengthPicker = false }
    if (addingVoice) AddFamilyVoiceSheet(bani, name, items) { addingVoice = false }
}

/** The saved line in the reader's letters, for "Continue from", or the time where there's no line to name. */
private fun continueLine(app: AmritBaniApp, bani: Int, track: Int, timed: Boolean, items: List<ReaderItem>): String? {
    val place = app.playback.places.bani(bani) ?: return null
    val row = place.row?.let { PlaybackLogic.continueRow(it, items.mapNotNull { item -> item.baniRow }) }
    // Past the last line this length shows, the same recording still carries on from its time.
    val pastTheEnd = place.row != null && row == null && items.isNotEmpty()
    if (!timed || pastTheEnd || (place.row == null && place.lineId == null)) {
        // Only for this same recording: another one starts from its top.
        return if (place.track == track && place.seconds >= 1) clock(place.seconds) else null
    }
    val item = items.firstOrNull { row != null && it.baniRow == row } ?: items.firstOrNull { it.line.id == place.lineId }
    return item?.let { app.recordings.shortText(it.line) }
}

@Composable
private fun Heading(name: String, gurmukhi: String?, lengthLabel: String?, onLength: () -> Unit) {
    val theme = LocalAppTheme.current
    Column(Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 4.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        if (LocalApp.current.strings.isPunjabi && !gurmukhi.isNullOrEmpty()) {
            Text(ReaderLogic.displayGurmukhi(gurmukhi), color = theme.primaryTextColor, fontFamily = SantLipi, fontSize = 26.sp, lineHeight = 44.sp, textAlign = TextAlign.Center)
        } else {
            Text(name, color = theme.primaryTextColor, style = Type.title, textAlign = TextAlign.Center)
            if (gurmukhi != null) Text(ReaderLogic.displayGurmukhi(gurmukhi), color = theme.secondaryTextColor, fontFamily = SantLipi, fontSize = 22.sp, lineHeight = 38.sp, textAlign = TextAlign.Center)
        }
        if (lengthLabel != null) TextButton(onLength) { Text(lengthLabel, color = theme.accentColor, style = Type.footnote, fontWeight = FontWeight.Medium) }
    }
}

@Composable
private fun LengthNote(name: String, length: TraditionLength, onChange: () -> Unit, onOk: () -> Unit) {
    val theme = LocalAppTheme.current
    Column(Modifier.fillMaxWidth().padding(vertical = 8.dp).clip(RoundedCornerShape(10.dp)).background(theme.cardBackgroundColor).padding(start = 14.dp, end = 14.dp, top = 14.dp)) {
        Text(tr("This is the %@ length. Your tradition may recite more of %@.", tr(length.label), name), color = theme.primaryTextColor, style = Type.subheadline)
        Row {
            TextButton(onChange) { Text(tr("Change length"), color = theme.accentColor, style = Type.subheadline, fontWeight = FontWeight.SemiBold) }
            TextButton(onOk) { Text(tr("OK"), color = theme.accentColor, style = Type.subheadline) }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun LengthSheet(onClose: () -> Unit) {
    val theme = LocalAppTheme.current
    ModalBottomSheet(onClose, containerColor = theme.backgroundColor) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 24.dp)) {
            Text(tr("Tradition length"), color = theme.primaryTextColor, style = Type.title)
            Text(tr("Traditions recite Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti at different lengths. Your choice changes both the text and the recording."),
                Modifier.padding(vertical = 12.dp), color = theme.secondaryTextColor, style = Type.subheadline)
            TraditionLengthPicker()
        }
    }
}
