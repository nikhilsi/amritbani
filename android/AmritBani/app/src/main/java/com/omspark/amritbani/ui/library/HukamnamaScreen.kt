package com.omspark.amritbani.ui.library

import android.text.format.DateFormat
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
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
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.omspark.amritbani.data.LinePlace
import com.omspark.amritbani.logic.Hukamnama
import com.omspark.amritbani.logic.HukamnamaLogic
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.Gear
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.Spinner
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.reader.GurbaniLine
import com.omspark.amritbani.ui.reader.LineActions
import com.omspark.amritbani.ui.reader.ReadingOptions
import com.omspark.amritbani.ui.reader.ReadingOptionsSheet
import com.omspark.amritbani.ui.tr
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

/** Today's Hukamnama: the day it's for, the shabad's lines from the app's own text, and the way to its ang. */
@Composable
fun HukamnamaScreen() {
    val app = LocalApp.current
    val hukamnama = app.hukamnama.current ?: return         // Home shows its row only when there is one
    val ids = hukamnama.lineIds
    val items by loaded(ids) { ReaderLogic.items(ids.mapNotNull(app.data::line)) }
    val place = ids.firstOrNull()?.let(app.data.index::locate)
    var options by remember { mutableStateOf(false) }
    // Amritsar's day may have changed since the app asked.
    LaunchedEffect(Unit) { app.hukamnama.refresh() }

    AppScreen(tr("Hukamnama"), Gear.Options { options = true }) { padding ->
        // The list waits for its lines: without them it would forget where it was, coming back from the ang.
        val lines = items ?: return@AppScreen Spinner(Modifier.padding(padding))
        CardList(padding) {
            item { DayHeading(hukamnama, app.hukamnama.note) }
            // Favorites and Share, as on every other line. Playing is on its ang, below.
            items(lines, key = { it.id }) { GurbaniLine(it, LineActions(sharePlace(app.data.index.locate(it.line.id) ?: place))) }
            if (place != null) item { OpenPage(place, ids[0]) }
        }
    }
    if (options) ReadingOptionsSheet(ReadingOptions(items.orEmpty().map { it.line })) { options = false }
}

@Composable
private fun DayHeading(hukamnama: Hukamnama, note: HukamnamaLogic.Note?) {
    val theme = LocalAppTheme.current
    Column(Modifier.fillMaxWidth().padding(top = 16.dp, bottom = 8.dp), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
        Text(tr("Hukamnama from Sri Harmandir Sahib"), color = theme.accentColor, style = Type.footnote, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
        Text(dayName(hukamnama, LocalConfiguration.current.locales[0]), Modifier.semantics { heading() }, color = theme.primaryTextColor,
            style = Type.title, textAlign = TextAlign.Center)
        val words = when (note) {
            HukamnamaLogic.Note.OFFLINE -> tr("This is the newest one AmritBani has. A new one comes when the %@ is online.", deviceName())
            HukamnamaLogic.Note.NOT_POSTED_YET -> tr("Today's hasn't been posted in Amritsar yet. This is the one before.")
            null -> return@Column
        }
        Text(words, color = theme.secondaryTextColor, style = Type.footnote, textAlign = TextAlign.Center)
    }
}

/** "Sunday, December 6", in the app's language. */
fun dayName(hukamnama: Hukamnama, locale: Locale): String =
    LocalDate.of(hukamnama.year, hukamnama.month, hukamnama.day)
        .format(DateTimeFormatter.ofPattern(DateFormat.getBestDateTimePattern(locale, "EEEEMMMMd"), locale))

/** Where a line is, on a shared card, as its page says it. By line: one shabad in five runs onto a second ang. */
@Composable
private fun sharePlace(place: LinePlace?): String = when (place?.source) {
    null -> tr("Hukamnama from Sri Harmandir Sahib")
    "G" -> tr("Sri Guru Granth Sahib Ji, Ang %@", place.page)
    else -> tr("Dasam Granth, page %@", place.page)
}

@Composable
private fun OpenPage(place: LinePlace, line: Int) {
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    Box(Modifier.fillMaxWidth().padding(top = 28.dp), Alignment.Center) {
        TextButton({ navigator.open(Route.Page(place.source, place.page, line)) }) {
            Icon(Icons.AutoMirrored.Outlined.MenuBook, null, tint = theme.accentColor)
            Text(if (place.source == "G") tr("Open Ang %@", place.page) else tr("Open page %@", place.page), Modifier.padding(start = 8.dp),
                color = theme.accentColor, style = Type.subheadline, fontWeight = FontWeight.Medium)
        }
    }
}
