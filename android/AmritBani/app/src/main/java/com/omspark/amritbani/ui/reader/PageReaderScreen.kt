package com.omspark.amritbani.ui.reader

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.keepScreenOn
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.omspark.amritbani.TestLaunch
import com.omspark.amritbani.data.BookAudio
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.logic.PlaybackLogic.BookSpot
import com.omspark.amritbani.logic.ReaderItem
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.Found
import com.omspark.amritbani.ui.Gear
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalLibrary
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.recordings.RecordShabadSheet
import com.omspark.amritbani.ui.recordings.RecordingCard
import com.omspark.amritbani.ui.tr
import java.util.UUID
import kotlin.math.abs
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.withIndex
import kotlinx.coroutines.launch

/** Where Play starts in the book. */
private sealed interface StartPoint {
    /** The top of this page. */
    data object PageTop : StartPoint
    /** The book's saved place. */
    data object Saved : StartPoint
    /** A tapped line, or the next line after it that the recording times. */
    class AtLine(val id: Int) : StartPoint
}

/**
 * One ang of Sri Guru Granth Sahib Ji ("G") or one page of the Dasam Granth ("D"), as iOS's PageReaderView. Swipe
 * sideways or use the buttons at the bottom to turn the page. Play plays the whole book from this page, on through the
 * pages after it; a tap on a line plays from that line. The page turns with the recitation unless Follow is off.
 *
 * [focusLine]: opened at a line, from search, favorites or the Hukamnama.
 */
@Composable
fun PageReaderScreen(source: String, start: Int, focusLine: Int?) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val library = LocalLibrary.current
    val settings = app.settings
    val playback = app.playback
    val recordings = app.recordings
    val isGranth = source == "G"
    val lastPage = ReaderLogic.pageCount.getValue(source)
    val bookKey = PlaybackLogic.bookKey(source)
    val bookName = recordings.bookName(source)

    var number by rememberSaveable { mutableIntStateOf(start) }
    /** The page drawn: the one before stays until the next is read. */
    val page by loaded(source, number) { app.data.page(source, number) }
    val items = remember(page) { ReaderLogic.items(page?.lines.orEmpty()) }
    val title = tr(if (isGranth) "Ang %@" else "Page %@", number)

    val bookRead by loaded(source, settings.preferredVoices[bookKey]) { Found(recordings.book(source)) }
    val book = bookRead?.it
    val latestBook by rememberUpdatedState(book)
    val voices = remember(source) { recordings.bookVoices(source).map { VoiceChoice(it.voiceId, it.voice) } }
    /** This book is the one in the player, in the voice chosen now. */
    val isLoaded = playback.setKey == bookKey && book != null && playback.now?.track?.voiceId == book?.voiceId

    val me = rememberSaveable { UUID.randomUUID().toString() }
    var options by remember { mutableStateOf(false) }
    /** Recording a shabad (#804), from the line held. */
    var recordingFrom by remember { mutableStateOf<Int?>(null) }
    var lineNote by remember { mutableStateOf<String?>(null) }
    /** The page last shown, 0 at first: coming back from another screen leaves the page where it was. */
    var shownPage by rememberSaveable { mutableIntStateOf(0) }
    /** The book is paused on another page, and the reader turned to this one or opened it: Play starts here. */
    var leftPlace by rememberSaveable { mutableStateOf(false) }
    /** Opened at a line: it's marked, and the page holds still until you play or tap. */
    var holdFollow by rememberSaveable { mutableStateOf(focusLine != null) }
    /**
     * Play from a page whose first line is dark starts a line early, on the page before. The page doesn't turn back to
     * that one; it waits until the recitation reaches this one.
     */
    var earliestPage by rememberSaveable { mutableStateOf<Int?>(null) }
    /** The row playing when that wait began: moving back past it ends the wait. */
    var earlyStartRow by rememberSaveable { mutableStateOf<Int?>(null) }

    /** The line the recitation is on: before a recording's first line, that one; once the book has ended, its last. */
    fun currentLine(): Int? = if (playback.startsOver) playback.entries.lastOrNull()?.lineId
        else playback.playingLineId ?: playback.entries.firstOrNull()?.lineId
    fun pageOf(line: Int?): Int? = line?.let(app.data.index::locate)?.takeIf { it.source == source }?.page
    /** isLoaded as of this moment, for what runs between two drawings of the screen. */
    fun loadedNow() = playback.setKey == bookKey && latestBook != null && playback.now?.track?.voiceId == latestBook?.voiceId

    /**
     * The reader came to this page: is the book paused on another one? Going by what the reader did, not by which page
     * the line is on: with Follow off the recitation moves on while the page stays, and Pause then Play carries on there.
     */
    fun updateLeftPlace(opened: Boolean = false) {
        leftPlace = loadedNow() && !playback.isPlaying && (pageOf(currentLine()) != number || (opened && playback.startsOver))
        if (leftPlace) playback.saveNow()
    }

    fun turn(step: Int) {
        if (number + step !in 1..lastPage) return
        number += step
        updateLeftPlace()
    }

    // Playing

    val savedPlace = playback.places.set(bookKey)?.place
    /** Where a line on this page starts: in the first recording covering the page that times it. */
    fun lineStart(id: Int, book: BookAudio): BookSpot? = PlaybackLogic.recordingsCovering(number, book).firstNotNullOfOrNull { i ->
        val entries = recordings.timing(book.recordings[i].track)
        entries.firstOrNull { it.lineId == id }?.let { PlaybackLogic.startTime(it.row, entries) }?.let { BookSpot(i, it) }
    }

    /** Load the whole book and play from a point in it. False when the point can't be placed. */
    fun play(point: StartPoint): Boolean {
        earliestPage = null
        earlyStartRow = null
        val book = latestBook ?: return false
        var at: BookSpot? = null
        when (point) {
            StartPoint.PageTop -> {}
            StartPoint.Saved -> {
                if (playback.setKey == bookKey) playback.saveNow()          // from where it is now, not 5 seconds ago
                at = playback.places.set(bookKey)?.place?.let { PlaybackLogic.resume(it, book, recordings::timing) }
            }
            is StartPoint.AtLine -> {
                at = lineStart(point.id, book)
                if (at == null) {
                    // No recording has this line, such as the Dasam Granth's last 94.
                    lineNote = app.strings.text("This line has no recording.")
                    return false
                }
            }
        }
        val spot = at ?: PlaybackLogic.startOfPage(number, book) ?: return false
        // Picking up where the Sehaj Paath stopped carries it on. Any other play here is looking something up, and
        // leaves the Sehaj Paath's place alone.
        val paath = playback.places.set(PlaybackLogic.sehajKey(source))?.place
        val saved = playback.places.set(bookKey)?.place
        val sehaj = point == StartPoint.Saved && paath != null && saved != null && paath.track == saved.track && abs(paath.seconds - saved.seconds) < 10
        holdFollow = false
        if (point == StartPoint.PageTop) earliestPage = number
        playback.load(recordings.bookPlaylist(book), spot.index, bookKey, bookName, app.data.audio.baseUrl, spot.seconds,
            autoplay = true, timing = recordings::timing, sehaj = sehaj)
        playback.startedBy = me
        return true
    }

    fun playFrom(item: ReaderItem) {
        // A tapped line is looking something up, so it leaves the Sehaj Paath, only when something plays. It leaves
        // first: leaving saves the place, which is then still where the paath was, not the tapped line.
        val entry = if (isLoaded) playback.entries.firstOrNull { it.lineId == item.line.id } else null
        if (entry != null) {
            playback.leaveSehaj()
            if (playback.playRow(entry.row)) {
                holdFollow = false
                playback.startedBy = me
                return
            }
        }
        if (play(StartPoint.AtLine(item.line.id))) playback.leaveSehaj()
    }

    // Following

    val list = rememberLazyListState()
    /** Brings a line of the page shown to the middle. */
    suspend fun show(line: Int, glide: Boolean) {
        val i = items.indexOfFirst { it.line.id == line }
        if (i >= 0) list.center(1 + i, glide)                               // after the page's heading
    }

    LaunchedEffect(page?.page) {
        val shown = page?.page ?: return@LaunchedEffect
        if (shown == shownPage) return@LaunchedEffect
        val opened = shownPage == 0
        shownPage = shown
        val playing = playback.playingLineId
        when {
            opened && focusLine != null -> show(focusLine, glide = false)
            // The page turned with the recitation: its line. Else the top.
            settings.followAlong && !holdFollow && loadedNow() && playing != null && items.any { it.line.id == playing } -> show(playing, glide = false)
            else -> list.scrollToItem(0)
        }
        if (opened) TestLaunch.play?.let { seconds ->
            TestLaunch.play = null
            while (latestBook == null) delay(50)
            play(StartPoint.PageTop)
            if (seconds > 0) playback.skip(seconds)
        }
    }
    val opening = remember { shownPage == 0 }
    LaunchedEffect(book != null) {
        // Opened, or back from another page that started the book since: the paath may be paused elsewhere.
        if (book != null && (opening || playback.startedBy != me)) updateLeftPlace(opened = opening)
    }
    LaunchedEffect(number) { if (leftPlace && pageOf(currentLine()) == number) leftPlace = false }       // back on the paath's page

    /** The line playing when this page last looked: on the way back, the page moves only if the paath has. */
    var seenLine by rememberSaveable { mutableStateOf(if (loadedNow()) playback.playingLineId else null) }
    LaunchedEffect(items) {
        launch {
            snapshotFlow { if (loadedNow()) playback.playingLineId else null }.withIndex().collectLatest { (n, id) ->
                val moved = id != seenLine
                seenLine = id
                if (n == 0 && !moved) return@collectLatest
                if (leftPlace && pageOf(currentLine()) == number) leftPlace = false        // moved here from the lock screen
                // Not at the end of the book, when the clock goes back to 0:00 of its last recording.
                if (!settings.followAlong || holdFollow || playback.startsOver || id == null) return@collectLatest
                val at = pageOf(id)
                val earliest = earliestPage
                if (earliest != null && at != null) {
                    val row = playback.playingRow ?: 0
                    if (at < earliest && row >= (earlyStartRow ?: row)) {
                        earlyStartRow = earlyStartRow ?: row
                        return@collectLatest
                    }
                    earliestPage = null
                    earlyStartRow = null
                }
                if (at != null && at != number) number = at else show(id, glide = true)
            }
        }
        // Turning Follow back on goes straight to the line being recited, turning the page if it's on another one.
        launch {
            snapshotFlow { settings.followAlong }.drop(1).collectLatest { on ->
                val id = currentLine()
                if (!on || !loadedNow() || id == null) return@collectLatest
                holdFollow = false
                val at = pageOf(id)
                if (at != null && at != number) {
                    if (at >= (earliestPage ?: 0)) number = at
                } else show(id, glide = true)
            }
        }
    }
    LaunchedEffect(Unit) {
        // Next, Previous or the lock screen moved to another recording: follow it even with Follow off.
        launch {
            snapshotFlow { playback.jumps }.drop(1).collect {
                earliestPage = null
                earlyStartRow = null
                if (loadedNow() && !holdFollow) pageOf(playback.playingLineId ?: playback.entries.firstOrNull()?.lineId)?.let { number = it }
            }
        }
        // Played, paused or failed with this page open.
        launch { snapshotFlow { playback.isPlaying }.drop(1).collect { leftPlace = false } }
    }
    LaunchedEffect(book?.voiceId) {
        // The voice changed while this book was playing: carry on in the new voice from the same line.
        val voice = book?.voiceId ?: return@LaunchedEffect
        if (playback.setKey != bookKey || playback.now?.track?.voiceId == voice) return@LaunchedEffect
        val wasPlaying = playback.isPlaying
        playback.saveNow()
        if (!(wasPlaying && play(StartPoint.Saved))) playback.stop()
    }
    LaunchedEffect(lineNote) {
        if (lineNote != null) {
            delay(4000)
            lineNote = null
        }
    }

    AppScreen(
        title, Gear.Options { options = true }, ready = page != null && bookRead != null,
        bottomBar = {
            Column(if (isLoaded && playback.isPlaying) Modifier.keepScreenOn() else Modifier) {
                if (playback.isPlaying && !isLoaded) PlayingElsewhere()
                lineNote?.let {
                    Text(it, Modifier.fillMaxWidth().background(theme.cardBackgroundColor).padding(8.dp).semantics { liveRegion = LiveRegionMode.Polite },
                        color = theme.primaryTextColor, style = Type.footnote, textAlign = TextAlign.Center)
                }
                book?.let { book ->
                    /** Play carries on with what's loaded, unless the reader has gone to another page since it was paused. */
                    val resumesHere = isLoaded && (playback.isPlaying || !leftPlace)
                    val savedHere = savedPlace?.lineId?.let { id -> items.firstOrNull { it.line.id == id } }?.line
                    PlayerBar(PlayerBarState(
                        resumesHere, VoiceChoice(book.voiceId, book.voice), voices, { settings.choose(it, bookKey) },
                        continueLine = if (resumesHere) null else savedHere?.let(recordings::shortText),
                        onPlay = { play(if (savedHere != null) StartPoint.Saved else StartPoint.PageTop) },
                        onResume = { holdFollow = false; playback.startedBy = me },
                        startOverLabel = tr(if (isGranth) "Top of the ang" else "Top of the page"),
                        onStartOver = { play(StartPoint.PageTop) },
                    ))
                }
            }
        },
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding).pointerInput(Unit) {
            var across = 0f
            detectHorizontalDragGestures(onDragStart = { across = 0f }, onDragEnd = {
                if (abs(across) > 80.dp.toPx()) turn(if (across < 0) 1 else -1)
            }) { _, amount -> across += amount }
        }, contentAlignment = Alignment.TopCenter) {
            LazyColumn(Modifier.widthIn(max = 720.dp).fillMaxSize().testTag("reader"), list,
                contentPadding = PaddingValues(start = 20.dp, end = 20.dp, bottom = 24.dp)) {
                item("top") {
                    val context = if (isGranth) ReaderLogic.raags(number, library.raags).map(recordings::name).filter { it.isNotEmpty() }.joinToString(" · ")
                        else ReaderLogic.composition(number, library.dasamCompositions)?.let { tr(it.name) } ?: ""
                    Column(Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 4.dp), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
                        Text(bookName, color = theme.accentColor, style = Type.footnote, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
                        Text(title, color = theme.primaryTextColor, style = Type.title)
                        if (context.isNotEmpty()) Text(context, color = theme.secondaryTextColor, style = Type.subheadline, textAlign = TextAlign.Center)
                    }
                }
                items(items, key = { it.line.id }) { item ->
                    val id = item.line.id
                    val shabad = item.line.s
                    // A shabad's recordings, above its first line on this page. In the line's own row, so the rows still count the lines.
                    if (shabad != null && (item.id == 0 || item.shabadBreak)) {
                        for (r in app.family.ofShabad(source, shabad)) RecordingCard(r, Modifier.padding(top = (settings.fontSize * 0.9f).dp))
                    }
                    val mark = when {
                        settings.followAlong && isLoaded && playback.litLineId == id -> LineMark.LIT
                        settings.followAlong && isLoaded && playback.litLineId == null && playback.playingLineId == id -> LineMark.MARKED
                        holdFollow && id == focusLine -> LineMark.MARKED
                        else -> LineMark.NONE
                    }
                    val place = tr(if (isGranth) "Sri Guru Granth Sahib Ji, Ang %@" else "Dasam Granth, page %@", page?.page ?: number)
                    val onRecord = if (app.hasSpeech && shabad != null) ({ recordingFrom = id }) else null
                    GurbaniLine(item, LineActions(place, if (book != null) ({ playFrom(item) }) else null, onRecord = onRecord), mark = mark, litWord = { playback.litWord })
                }
                item("turn") {
                    Row(Modifier.fillMaxWidth().padding(top = 36.dp)) {
                        if (number > 1) TextButton({ turn(-1) }) {
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, null, tint = theme.accentColor)
                            Text(tr(if (isGranth) "Ang %@" else "Page %@", number - 1), color = theme.accentColor, style = Type.subheadline, fontWeight = FontWeight.Medium)
                        }
                        Spacer(Modifier.weight(1f))
                        if (number < lastPage) TextButton({ turn(1) }) {
                            Text(tr(if (isGranth) "Ang %@" else "Page %@", number + 1), color = theme.accentColor, style = Type.subheadline, fontWeight = FontWeight.Medium)
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = theme.accentColor)
                        }
                    }
                }
            }
        }
    }

    if (options) ReadingOptionsSheet(ReadingOptions(items.map { it.line }, book?.voiceId, voices, { settings.choose(it, bookKey) })) { options = false }
    recordingFrom?.let { line -> RecordShabadSheet(line) { recordingFrom = null } }
}
