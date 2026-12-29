package com.omspark.amritbani.ui.library

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.Numbers
import androidx.compose.material.icons.filled.PlayCircle
import androidx.compose.material.icons.filled.Replay
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.data.DasamComposition
import com.omspark.amritbani.data.Raag
import com.omspark.amritbani.logic.Place
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.player.Playback
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.CardDivider
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.CardRow
import com.omspark.amritbani.ui.CardSection
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalLibrary
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.NameWithGurmukhi
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.cardItems
import com.omspark.amritbani.ui.tr
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

// The two books by section, their page numbers, and the Sehaj Paath: iOS's BrowseViews.swift. "G" is Sri Guru Granth
// Sahib Ji and "D" the Dasam Granth.

/** Sri Guru Granth Sahib Ji by raag section, with a way to jump to any ang. */
@Composable
fun RaagListScreen() {
    val recordings = LocalApp.current.recordings
    val navigator = LocalNavigator.current
    val raags = LocalLibrary.current.raags
    AppScreen(tr("Sri Guru Granth Sahib Ji")) { padding ->
        CardList(padding) {
            item { BookActions("G") }
            cardItems(raags) { raag ->
                CardRow({ navigator.open(Route.Raag(raag.id)) }) {
                    NameAndDetail(rangeLabel("G", raag.angRange)) { NameWithGurmukhi(recordings.name(raag), raag.g) }
                }
            }
        }
    }
}

/** The Dasam Granth by composition. "Further compositions" (page 1428) lists its compositions as banis. */
@Composable
fun DasamScreen() {
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    val all = LocalLibrary.current.dasamCompositions
    AppScreen(tr("Dasam Granth")) { padding ->
        CardList(padding) {
            item { BookActions("D") }
            cardItems(all.filter { it.banis == null }) { composition ->
                CardRow({ navigator.open(Route.Composition(composition.page)) }) {
                    NameAndDetail(rangeLabel("D", ReaderLogic.pages(composition, all))) {
                        Text(tr(composition.name), color = theme.primaryTextColor, style = Type.headline)
                    }
                }
            }
            for (further in all) further.banis?.let { banis ->
                baniGroup(banis) { tr("%@, page %@", tr(further.name), further.page) }
            }
        }
    }
}

/** The angs of one raag section. */
@Composable
fun RaagScreen(raag: Raag) = PagesScreen("G", raag.angRange, LocalApp.current.recordings.name(raag).ifEmpty { tr("Raag") }, raag.g)

/** The pages of one Dasam Granth composition. */
@Composable
fun CompositionScreen(composition: DasamComposition) =
    PagesScreen("D", ReaderLogic.pages(composition, LocalLibrary.current.dasamCompositions), tr(composition.name), null)

/** "Angs 14 to 93" or "Pages 1 to 10", or the one there is. */
@Composable
private fun rangeLabel(source: String, range: IntRange): String =
    if (range.first == range.last) pageLabel(source, range.first)
    else tr(if (source == "G") "Angs %@ to %@" else "Pages %@ to %@", range.first, range.last)

@Composable
private fun pageLabel(source: String, page: Int): String = tr(if (source == "G") "Ang %@" else "Page %@", page)

// Page numbers

/** A part of a book: its name, then its ang or page numbers in a grid. The cells grow with the phone's text size. */
@Composable
private fun PagesScreen(source: String, range: IntRange, name: String, gurmukhi: String?) {
    val theme = LocalAppTheme.current
    val isPunjabi = LocalApp.current.strings.isPunjabi
    val growth = with(LocalDensity.current) { 17.sp.toDp() / 17.dp }.coerceAtLeast(1f)
    AppScreen(name) { padding ->
        Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.TopCenter) {
            LazyVerticalGrid(
                GridCells.Adaptive(64.dp * growth), Modifier.widthIn(max = 720.dp).fillMaxSize(), contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp), horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                item(span = { GridItemSpan(maxLineSpan) }) {
                    Column(Modifier.padding(vertical = 6.dp), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
                        Text(name, color = theme.primaryTextColor, style = Type.title, textAlign = TextAlign.Center)
                        // In Punjabi the name is already Gurmukhi.
                        if (!isPunjabi && !gurmukhi.isNullOrEmpty()) Text(ReaderLogic.displayGurmukhi(gurmukhi), color = theme.secondaryTextColor,
                            fontFamily = SantLipi, fontSize = 22.sp, lineHeight = 37.sp, textAlign = TextAlign.Center)
                        Text(rangeLabel(source, range), color = theme.secondaryTextColor, style = Type.subheadline, textAlign = TextAlign.Center)
                    }
                }
                items(range.last - range.first + 1) { i -> PageCell(source, range.first + i, Modifier.heightIn(min = 48.dp * growth)) }
            }
        }
    }
}

@Composable
private fun PageCell(source: String, page: Int, modifier: Modifier) {
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    val label = pageLabel(source, page)
    Box(
        modifier.clip(RoundedCornerShape(8.dp)).background(theme.cardBackgroundColor)
            .clickable(role = Role.Button) { navigator.open(Route.Page(source, page)) },
        contentAlignment = Alignment.Center,
    ) {
        Text(page.toString(), Modifier.clearAndSetSemantics { contentDescription = label }, color = theme.primaryTextColor,
            style = Type.body.copy(fontFeatureSettings = "tnum"), maxLines = 1)
    }
}

/** Over a book's sections: its Play rows, and Go to an ang or a page. */
@Composable
private fun BookActions(source: String) {
    var asking by rememberSaveable { mutableStateOf(false) }
    Column {
        BookPlaySection(source)
        CardSection { ActionRow(Icons.Filled.Numbers, tr(if (source == "G") "Go to an ang" else "Go to a page")) { asking = true } }
        Spacer(Modifier.height(14.dp))
    }
    if (asking) GoToPageDialog(source) { asking = false }
}

/** Asks for an ang or page number and opens it. Open waits until the number is one the book has. */
@Composable
private fun GoToPageDialog(source: String, onClose: () -> Unit) {
    val navigator = LocalNavigator.current
    val last = ReaderLogic.pageCount.getValue(source)
    var text by rememberSaveable { mutableStateOf("") }
    val number = text.trim().toIntOrNull()?.takeIf { it in 1..last }
    fun open() {
        if (number == null) return
        onClose()
        navigator.open(Route.Page(source, number))
    }
    AlertDialog(
        onClose,
        title = { Text(tr(if (source == "G") "Go to an ang" else "Go to a page"), style = Type.title) },
        text = {
            val focus = remember { FocusRequester() }
            LaunchedEffect(Unit) { focus.requestFocus() }
            Column(Modifier.verticalScroll(rememberScrollState()), Arrangement.spacedBy(12.dp)) {
                Text(tr(if (source == "G") "Sri Guru Granth Sahib Ji has 1430 angs." else "The Dasam Granth has 1428 pages."), style = Type.body)
                OutlinedTextField(
                    text, { text = it }, Modifier.fillMaxWidth().focusRequester(focus), textStyle = Type.body,
                    placeholder = { Text(tr("1 to %@", last), style = Type.body) },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number, imeAction = ImeAction.Go),
                    keyboardActions = KeyboardActions(onGo = { open() }), singleLine = true,
                )
            }
        },
        confirmButton = { TextButton({ open() }, enabled = number != null) { Text(tr("Open"), style = Type.headline) } },
        dismissButton = { TextButton(onClose) { Text(tr("Cancel"), style = Type.headline) } },
    )
}

// The Sehaj Paath

/**
 * Play all and Continue for a whole book: a Sehaj Paath stretched over weeks. Its place is kept apart from the book's
 * own, so looking up a shabad doesn't move it. Starting again asks first: one tap would lose weeks of reading.
 */
@Composable
private fun BookPlaySection(source: String) {
    val app = LocalApp.current
    val navigator = LocalNavigator.current
    val playback = app.playback
    val scope = rememberCoroutineScope()
    var starting by remember { mutableStateOf(false) }
    var askRestart by rememberSaveable { mutableStateOf(false) }
    if (app.recordings.bookVoices(source).isEmpty()) return

    val key = PlaybackLogic.bookKey(source)
    val sehajKey = PlaybackLogic.sehajKey(source)
    fun pageOf(line: Int?): Int? = line?.let(app.data.index::locate)?.page
    /** The page the Sehaj Paath is at, or null when none is under way. A book's saved place always has its line. */
    val saved = playback.places.set(sehajKey)?.let { pageOf(it.place.lineId) ?: 1 }

    /** Load the whole book at the Sehaj Paath's place, or at its first page, and open the page. */
    fun play(fromPlace: Boolean) {
        if (starting) return            // a second tap while the book is read
        starting = true
        if (fromPlace && playback.setKey == key && playback.isSehaj) playback.saveNow()       // where it is now, not 5 seconds ago
        val place = if (fromPlace) playback.places.set(sehajKey)?.place else null
        scope.launch {
            val start = withContext(Dispatchers.IO) { bookStart(app, source, place) }
            starting = false
            if (start == null) return@launch
            playback.load(start.items, start.spot.index, key, app.recordings.bookName(source), app.data.audio.baseUrl, start.spot.seconds,
                autoplay = true, timing = app.data::timing, sehaj = true)
            navigator.open(Route.Page(source, start.page))
        }
    }

    CardSection {
        if (playback.setKey == key && playback.isPlaying) {
            // The page playing; before a recording's first line, the saved place's.
            val page = pageOf(playback.playingLineId) ?: saved ?: 1
            ActionRow(Icons.AutoMirrored.Filled.VolumeUp, tr("Playing: %@", pageInText(source, page))) { navigator.open(Route.Page(source, page)) }
        } else if (saved != null) {
            ActionRow(Icons.Filled.PlayCircle, tr("Continue Sehaj Paath: %@", pageInText(source, saved))) { play(fromPlace = true) }
            CardDivider()
            ActionRow(Icons.Filled.Replay, tr("Play from %@", pageInText(source, 1))) { if (saved > 1) askRestart = true else play(fromPlace = false) }
        } else ActionRow(Icons.Filled.PlayCircle, tr("Play all")) { play(fromPlace = false) }
    }

    if (askRestart) {
        val first = pageInText(source, 1)
        AlertDialog(
            { askRestart = false },
            title = { Text(tr("Start again from %@?", first), style = Type.title) },
            text = {
                Text(tr("Your Sehaj Paath is at %@. This moves it to %@.", pageInText(source, saved ?: 1), first),
                    Modifier.verticalScroll(rememberScrollState()), style = Type.body)
            },
            confirmButton = {
                TextButton({ askRestart = false; play(fromPlace = false) }) { Text(tr("Start from %@", first), style = Type.headline) }
            },
            dismissButton = { TextButton({ askRestart = false }) { Text(tr("Cancel"), style = Type.headline) } },
        )
    }
}

/** A page inside a sentence: "Ang 5", or "page 5" with a small p. */
@Composable
private fun pageInText(source: String, page: Int): String = tr(if (source == "G") "Ang %@" else "page %@", page)

/** A book ready to play: its playlist, where to start, and the page to open. */
private class BookStart(val items: List<Playback.Item>, val spot: PlaybackLogic.BookSpot, val page: Int)

/** From `place`, or from the first page. It reads the disk, so call it off the main thread. */
private fun bookStart(app: AmritBaniApp, source: String, place: Place?): BookStart? {
    val book = app.recordings.book(source) ?: return null
    val page = place?.let { app.recordings.pageOf(it, source) } ?: 1
    val spot = place?.let { PlaybackLogic.resume(it, book, app.data::timing) } ?: PlaybackLogic.startOfPage(page, book) ?: return null
    app.data.timing(book.recordings[spot.index].track)          // kept in memory, so the player doesn't wait for the disk
    return BookStart(app.recordings.bookPlaylist(book), spot, page)
}
