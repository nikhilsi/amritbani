package com.omspark.amritbani.ui.library

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.automirrored.outlined.HelpOutline
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.outlined.Mic
import androidx.compose.material.icons.outlined.PlayCircle
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.TestLaunch
import com.omspark.amritbani.data.BaniSet
import com.omspark.amritbani.data.Strings
import com.omspark.amritbani.logic.Hukamnama
import com.omspark.amritbani.logic.HukamnamaLogic
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.logic.SearchLogic
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.BarButton
import com.omspark.amritbani.ui.CardDivider
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.CardRow
import com.omspark.amritbani.ui.CardSection
import com.omspark.amritbani.ui.LineRow
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalLibrary
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.Segments
import com.omspark.amritbani.ui.Spinner
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.cardItems
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.tr
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.channels.FileChannel
import java.util.Locale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

/**
 * The home screen, as iOS's LibraryView: the search, the place to pick up and today's Hukamnama, Find by listening, the
 * daily banis by time of day, then the library. While there are words to search for, the results take the rows' place.
 *
 * [homeResets] goes up each time the house is tapped, which also clears a search. Back from a result keeps it.
 */
@Composable
fun HomeScreen(homeResets: Int) {
    val app = LocalApp.current
    val navigator = LocalNavigator.current
    val keyboard = LocalSoftwareKeyboardController.current
    val mode = SearchLogic.Mode.of(app.settings.searchMode)

    var query by rememberSaveable { mutableStateOf("") }
    /** The search was tapped: its field and the three ways to search show until it's closed. */
    var searchOpen by rememberSaveable { mutableStateOf(false) }
    /** Only a tap on the search brings up the keyboard, not coming back to a search left open. */
    var searchTapped by remember { mutableStateOf(false) }
    /** The lines found, by ID. Saved with the list's place, so coming back from a result changes nothing. */
    var hits by rememberSaveable { mutableStateOf(emptyList<Int>()) }
    /** The search whose results are in `hits`. */
    var shownKey by rememberSaveable { mutableStateOf("") }
    var searchFailed by remember { mutableStateOf(false) }
    var listening by rememberSaveable { mutableStateOf(false) }
    val homeList = rememberLazyListState()
    val resultList = rememberLazyListState()

    val words = query.trim()
    /** The way and the words searched: a search runs only when these change. */
    val searchKey = "${mode.key}|$words"

    fun closeSearch() {
        query = ""
        searchOpen = false
        searchTapped = false
    }

    BackHandler(searchOpen) { closeSearch() }
    var seenResets by rememberSaveable { mutableIntStateOf(homeResets) }
    LaunchedEffect(homeResets) {
        // Lower after Android restarts the app: the count starts again, and that isn't a tap on the house.
        if (homeResets > seenResets) closeSearch()
        seenResets = homeResets
    }
    LaunchedEffect(Unit) {
        app.hukamnama.refresh()
        TestLaunch.query?.let {
            TestLaunch.query = null
            searchOpen = true
            query = it
        }
    }
    LaunchedEffect(searchKey) {
        if (words.isEmpty()) {
            // Old results stay only while the words are being changed, not for the next search.
            hits = emptyList()
            shownKey = ""
        } else if (searchKey != shownKey) {
            delay(200)
            val found = withContext(Dispatchers.IO) { runCatching { BookSearch.find(app, words, mode) }.getOrNull() }
            searchFailed = found == null
            hits = found.orEmpty()
            shownKey = searchKey
            resultList.requestScrollToItem(0)
        }
    }

    /** Null on a phone without the memory for it: nothing on Home offers it there. */
    val onListen: (() -> Unit)? = if (!app.hasSpeech) null else ({
        keyboard?.hide()
        listening = true
    })

    AppScreen(
        tr("AmritBani"),
        start = { BarButton(Icons.AutoMirrored.Outlined.HelpOutline, tr("Help")) { navigator.open(Route.Help) } },
    ) { padding ->
        Column(Modifier.fillMaxSize().padding(padding), horizontalAlignment = Alignment.CenterHorizontally) {
            if (searchOpen) {
                SearchField(query, mode, takeFocus = searchTapped, onChange = { query = it }, onClose = ::closeSearch)
                SearchChoices(mode, onListen)
            } else {
                SearchButton(mode) {
                    searchOpen = true
                    searchTapped = true
                }
            }
            when {
                words.isEmpty() -> HomeRows(homeList, onListen)
                searchFailed -> SearchNote(tr("Search isn't available in this build."))
                hits.isNotEmpty() -> SearchResults(hits, resultList)
                shownKey == searchKey -> SearchNote(tr("No lines found"))
                // Only before the first results: later searches keep the last ones on screen while they run.
                else -> Spinner()
            }
        }
    }
    if (listening) FindByListeningSheet { listening = false }
}

// Search

/**
 * Searches both books and gives the line IDs. One for the process. Its files are read in place from the APK, so they take
 * almost no memory. A search takes a moment: call it off the main thread.
 */
private object BookSearch {
    @Volatile private var logic: SearchLogic? = null

    fun find(app: AmritBaniApp, words: String, mode: SearchLogic.Mode): List<Int> {
        val search = logic ?: SearchLogic { map(app, it) }.also { logic = it }
        return search.search(words, mode).map { app.data.index.ids[it] }
    }

    private fun map(app: AmritBaniApp, name: String): ByteBuffer = app.assets.openFd("Data/$name").use { fd ->
        FileInputStream(fd.fileDescriptor).channel.map(FileChannel.MapMode.READ_ONLY, fd.startOffset, fd.declaredLength)
    }
}

/** What to type, for the way of searching that's chosen. */
@Composable
private fun searchPrompt(mode: SearchLogic.Mode): String = when (mode) {
    SearchLogic.Mode.FIRST_LETTERS -> tr("First letters, like ਸਸਨਹ or ssnh")
    SearchLogic.Mode.ROMAN -> tr("Words in Roman letters")
    SearchLogic.Mode.ENGLISH -> tr("English words")
}

@Composable
private fun searchExample(mode: SearchLogic.Mode): String = when (mode) {
    SearchLogic.Mode.FIRST_LETTERS -> tr("ssnh finds sochai soch na hoviee")
    SearchLogic.Mode.ROMAN -> tr("Words as they sound, like waheguru or sat naam")
    SearchLogic.Mode.ENGLISH -> tr("Words from the translation, like true name")
}

/** The field, the button that looks like it and the choices under it: as wide as the cards, at most 720 dp. */
private val searchWidth = Modifier.widthIn(max = 720.dp).fillMaxWidth().padding(horizontal = 16.dp)
private val searchShape = RoundedCornerShape(28.dp)

/**
 * The search before it's opened: a button that looks like the field. The field itself is only there while a search is
 * open, because Android 8 puts the cursor back in any field on screen when the keyboard is sent away.
 */
@Composable
private fun SearchButton(mode: SearchLogic.Mode, onOpen: () -> Unit) {
    val theme = LocalAppTheme.current
    Row(
        searchWidth.clip(searchShape).background(theme.cardBackgroundColor)
            .clickable(onClickLabel = tr("Search"), role = Role.Button, onClick = onOpen)
            .heightIn(min = 56.dp).padding(horizontal = 12.dp).testTag("home.search"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Filled.Search, null, tint = theme.secondaryTextColor)
        Text(searchPrompt(mode), Modifier.padding(start = 16.dp), color = theme.secondaryTextColor, style = Type.subheadline)
    }
}

@Composable
private fun SearchField(query: String, mode: SearchLogic.Mode, takeFocus: Boolean, onChange: (String) -> Unit, onClose: () -> Unit) {
    val theme = LocalAppTheme.current
    val keyboard = LocalSoftwareKeyboardController.current
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { if (takeFocus) focus.requestFocus() }
    TextField(
        query, onChange, searchWidth.focusRequester(focus).testTag("home.search"),
        textStyle = Type.body,
        placeholder = { Text(searchPrompt(mode), style = Type.subheadline) },
        leadingIcon = { Icon(Icons.Filled.Search, null, tint = theme.secondaryTextColor) },
        trailingIcon = { IconButton(onClose) { Icon(Icons.Filled.Close, tr("Close"), tint = theme.secondaryTextColor) } },
        keyboardOptions = KeyboardOptions(KeyboardCapitalization.None, autoCorrectEnabled = false, imeAction = ImeAction.Search),
        keyboardActions = KeyboardActions(onSearch = { keyboard?.hide() }),
        singleLine = true,
        shape = searchShape,
        colors = TextFieldDefaults.colors(focusedIndicatorColor = Color.Transparent, unfocusedIndicatorColor = Color.Transparent),
    )
}

/** The three ways to search, Find by listening beside them, and an example of the way chosen. */
@Composable
private fun SearchChoices(mode: SearchLogic.Mode, onListen: (() -> Unit)?) {
    val theme = LocalAppTheme.current
    val settings = LocalApp.current.settings
    val searchBy = tr("Search by")
    // A phone turned sideways has room for the keyboard and little else, so the example line goes there.
    val roomy = LocalConfiguration.current.screenHeightDp >= 480
    // Three choices share one row: past this size their words would break in the middle. The iPhone's don't grow at all.
    val density = LocalDensity.current
    CompositionLocalProvider(LocalDensity provides Density(density.density, density.fontScale.coerceAtMost(1.3f))) {
        Column(searchWidth.padding(top = 8.dp, bottom = 8.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Segments(
                    listOf(
                        SearchLogic.Mode.FIRST_LETTERS to tr("First letters"),
                        SearchLogic.Mode.ROMAN to tr("Roman"),
                        SearchLogic.Mode.ENGLISH to tr("English"),
                    ),
                    mode, Modifier.weight(1f).semantics { contentDescription = searchBy },
                ) { settings.searchMode = it.key }
                if (onListen != null) IconButton(onListen, Modifier.padding(start = 8.dp).testTag("search.listen")) {
                    Icon(Icons.Filled.GraphicEq, tr("Find by listening"), tint = theme.accentColor)
                }
            }
            // All three examples take their place and only the chosen one shows, so the results don't jump when the way changes.
            if (roomy) Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                for (each in SearchLogic.Mode.entries) {
                    Text(searchExample(each), if (each == mode) Modifier else Modifier.alpha(0f).clearAndSetSemantics {},
                        color = theme.secondaryTextColor, style = Type.footnote, textAlign = TextAlign.Center)
                }
            }
        }
    }
}

@Composable
private fun SearchResults(hits: List<Int>, state: LazyListState) {
    val index = LocalApp.current.data.index
    val navigator = LocalNavigator.current
    CardList(PaddingValues(), state) {
        cardItems(hits, key = { it }) { id ->
            CardRow({ index.locate(id)?.let { navigator.open(Route.Page(it.source, it.page, id)) } }) { LineRow(id, Modifier.weight(1f)) }
        }
        if (hits.size >= SearchLogic.LIMIT) item {
            Text(tr("Showing the first 200 lines. Type more to see fewer."), Modifier.fillMaxWidth().padding(horizontal = 32.dp, vertical = 16.dp),
                color = LocalAppTheme.current.secondaryTextColor, style = Type.footnote, textAlign = TextAlign.Center)
        }
    }
}

/** What to say in place of results. Read out when it comes. */
@Composable
private fun SearchNote(text: String) {
    Text(text, Modifier.padding(horizontal = 32.dp, vertical = 24.dp).semantics { liveRegion = LiveRegionMode.Polite },
        color = LocalAppTheme.current.secondaryTextColor, style = Type.body, textAlign = TextAlign.Center)
}

// Home's rows

@Composable
private fun HomeRows(state: LazyListState, onListen: (() -> Unit)?) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val library = LocalLibrary.current
    CardList(PaddingValues(), state) {
        item {
            // The bar's title already says AmritBani, so the screen reader skips this one.
            Text(tr("ਅੰਮ੍ਰਿਤ ਬਾਣੀ"), Modifier.fillMaxWidth().padding(top = 4.dp).clearAndSetSemantics {}, color = theme.primaryTextColor,
                fontFamily = SantLipi, fontWeight = FontWeight.Medium, fontSize = 34.sp, lineHeight = 57.sp, textAlign = TextAlign.Center)
        }
        item {
            val place = pickUp(app)
            val today = app.hukamnama.current
            if (place != null || today != null) CardSection {
                if (place != null) PickUpRow(place)
                if (place != null && today != null) CardDivider()
                if (today != null) HukamnamaRow(today)
            }
        }
        // My recordings shows once there's one. The list is beside Favorites too, behind the heart.
        val recordings = app.family.recordings.size
        if (onListen != null || recordings > 0) item {
            CardSection {
                if (onListen != null) ListenRow(onListen)
                if (onListen != null && recordings > 0) CardDivider()
                if (recordings > 0) RecordingsRow(recordings)
            }
        }
        item {
            CardSection {
                library.sets.forEachIndexed { i, set ->
                    if (i > 0) CardDivider()
                    HomeRow(Route.Set(set.key), "home.set.${set.key}", tr(set.name), setDetail(set))
                }
            }
        }
        item {
            CardSection {
                HomeRow(Route.AllBanis, "home.allBanis", tr("All banis"), library.banis.size.toString())
                CardDivider()
                HomeRow(Route.Raags, "home.granth", tr("Sri Guru Granth Sahib Ji"), tr("1430 angs"))
                CardDivider()
                HomeRow(Route.Dasam, "home.dasam", tr("Dasam Granth"), tr("1428 pages"))
            }
        }
    }
}

/** A set's detail: its one bani's name, or how many banis it holds. */
@Composable
private fun setDetail(set: BaniSet): String =
    if (set.banis.size == 1) LocalApp.current.recordings.name(set.banis[0]) else tr("%lld banis", set.banis.size)

@Composable
private fun HomeRow(route: Route, tag: String, title: String, detail: String) {
    val navigator = LocalNavigator.current
    CardRow({ navigator.open(route) }, Modifier.testTag(tag)) {
        NameAndDetail(detail) { Text(title, color = LocalAppTheme.current.primaryTextColor, style = Type.headline) }
    }
}

/** A name with a short detail at its right. When the two don't fit side by side, the detail goes under the name. */
@Composable
internal fun RowScope.NameAndDetail(detail: String, name: @Composable () -> Unit) {
    FlowRow(Modifier.weight(1f), horizontalArrangement = Arrangement.SpaceBetween, itemVerticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.padding(end = 8.dp)) { name() }
        Text(detail, color = LocalAppTheme.current.secondaryTextColor, style = Type.caption)
    }
}

@Composable
private fun ListenRow(onListen: () -> Unit) {
    val theme = LocalAppTheme.current
    CardRow(onListen, Modifier.testTag("home.findByListening"), chevron = false) {
        Icon(Icons.Filled.GraphicEq, null, Modifier.size(28.dp), tint = theme.accentColor)
        Column(Modifier.weight(1f).padding(start = 12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(tr("Find by listening"), color = theme.primaryTextColor, style = Type.headline)
            Text(tr("Hold your %@ near kirtan", deviceName()), color = theme.secondaryTextColor, style = Type.footnote)
        }
    }
}

@Composable
private fun RecordingsRow(count: Int) {
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    CardRow({ navigator.open(Route.MyRecordings) }, Modifier.testTag("home.recordings")) {
        Icon(Icons.Outlined.Mic, null, Modifier.padding(end = 12.dp).size(28.dp), tint = theme.accentColor)
        NameAndDetail(count.toString()) { Text(tr("My recordings"), color = theme.primaryTextColor, style = Type.headline) }
    }
}

// Continue

/** Where to pick up: what Continue says and opens. It never starts the sound. */
private class PickUp(
    val route: Route, val isPlaying: Boolean,
    /** The set it was played in, by name. */
    val set: String?,
    val title: String,
    /** The line playing while it plays, so the row keeps up, else the saved line. */
    val lineId: Int?,
    val seconds: Double,
)

/** The book, set or bani played last, or null when there's none, or it was heard to its end. */
@Composable
private fun pickUp(app: AmritBaniApp): PickUp? {
    val playback = app.playback
    val lastSet = playback.lastSet
    if (lastSet != null && lastSet.startsWith("book.")) {
        val saved = playback.places.set(lastSet)?.place
        val line = (if (playback.setKey == lastSet) playback.playingLineId else null) ?: saved?.lineId
        val place = line?.let(app.data.index::locate)
        if (place != null) {
            val title = tr(if (place.source == "G") "Sri Guru Granth Sahib Ji, Ang %@" else "Dasam Granth, page %@", place.page)
            return PickUp(Route.Page(place.source, place.page), playback.isPlaying && playback.setKey == lastSet, null, title, line, 0.0)
        }
    }
    val bani = playback.lastBani ?: return null
    val saved = playback.places.bani(bani)
    val isLoaded = playback.now?.baniId == bani
    val set = LocalLibrary.current.sets.firstOrNull { it.key == lastSet }
    return PickUp(
        if (set != null) Route.SetPlayer(set.key) else Route.Bani(bani), playback.isPlaying && isLoaded, set?.let { tr(it.name) },
        app.recordings.name(bani), (if (isLoaded) playback.playingLineId else null) ?: saved?.lineId, saved?.seconds ?: 0.0,
    )
}

@Composable
private fun PickUpRow(place: PickUp) {
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    CardRow({ navigator.open(place.route) }) {
        Icon(if (place.isPlaying) Icons.AutoMirrored.Filled.VolumeUp else Icons.Outlined.PlayCircle, null, Modifier.size(28.dp), tint = theme.accentColor)
        Column(Modifier.weight(1f).padding(start = 12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(if (place.set != null) tr("Continue %@", place.set) else tr("Continue"), color = theme.accentColor,
                style = Type.caption, fontWeight = FontWeight.SemiBold)
            Text(place.title, color = theme.primaryTextColor, style = Type.headline)
            if (place.lineId != null) PreviewLine(place.lineId)
            else if (place.seconds >= 1) {
                // A recording with no line timings: the time.
                val s = place.seconds.toInt()
                Text("%d:%02d".format(Locale.ROOT, s / 60, s % 60), color = theme.secondaryTextColor, style = Type.footnote)
            }
        }
    }
}

/** A line in the reader's own letters, on one row and cut short on purpose. Its place is kept while it's read. */
@Composable
private fun PreviewLine(lineId: Int) {
    val app = LocalApp.current
    val line by loaded(lineId) { app.data.line(lineId) }
    // In Punjabi these letters are Gurmukhi, which needs its own font and taller rows.
    val style = if (app.strings.isPunjabi) Type.footnote.copy(fontFamily = SantLipi, lineHeight = 22.sp) else Type.footnote
    Text(line?.let(app.recordings::shortText) ?: " ", Modifier.testTag("home.preview"), color = LocalAppTheme.current.secondaryTextColor,
        style = style, maxLines = 1, overflow = TextOverflow.Ellipsis)
}

// Today's Hukamnama

/** The day, then the Hukamnama's first line that isn't a heading, cut short on purpose. */
@Composable
private fun HukamnamaRow(today: Hukamnama) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    val language = app.strings.language
    val day = remember(today, language) { dayName(today, Strings.locale(language)) }
    val line by loaded(today) { HukamnamaLogic.firstLine(today.lineIds, app.data::line) }
    CardRow({ navigator.open(Route.Hukamnama) }) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(tr("Hukamnama · %@", day), color = theme.accentColor, style = Type.caption, fontWeight = FontWeight.SemiBold)
            Text(line?.let { ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(it.g)) } ?: " ", Modifier.testTag("home.preview"),
                color = theme.primaryTextColor, fontFamily = SantLipi, fontSize = 18.sp, lineHeight = 30.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
            line?.let(app.recordings::lettersUnder)?.let {
                Text(it, Modifier.testTag("home.preview"), color = theme.secondaryTextColor, style = Type.footnote, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}
