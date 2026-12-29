package com.omspark.amritbani.ui

import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.data.BaniSummary
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.state.TraditionLength
import com.omspark.amritbani.theme.LocalAppTheme

/** A line in a list (search results, favorites): the line in Gurmukhi, the letters under it, and where it is. */
@Composable
fun LineRow(lineId: Int, modifier: Modifier = Modifier) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val line by loaded(lineId) { app.data.line(lineId) }
    val place = app.recordings.pageTitle(lineId) ?: ""
    Column(modifier.clearAndSetSemantics { contentDescription = listOfNotNull(line?.r, place).filter { it.isNotEmpty() }.joinToString(". ") },
        verticalArrangement = Arrangement.spacedBy(3.dp)) {
        // The line's height is kept while it's read, so the list doesn't jump.
        Text(line?.let { ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(it.g)) } ?: " ",
            color = theme.primaryTextColor, fontFamily = SantLipi, fontSize = 19.sp, lineHeight = 31.sp)
        line?.let(app.recordings::lettersUnder)?.let {
            Text(it, color = theme.secondaryTextColor, style = Type.footnote, maxLines = 2, overflow = TextOverflow.Ellipsis)
        }
        if (place.isNotEmpty()) Text(place, color = theme.accentColor, style = Type.caption, fontWeight = FontWeight.SemiBold)
    }
}

/** A bani's name with its Gurmukhi name under it. In Punjabi the name is already Gurmukhi. */
@Composable
fun BaniName(bani: BaniSummary?, modifier: Modifier = Modifier) {
    val app = LocalApp.current
    NameWithGurmukhi(bani?.let(app.recordings::name) ?: "", bani?.g, modifier)
}

@Composable
fun NameWithGurmukhi(name: String, gurmukhi: String?, modifier: Modifier = Modifier) {
    val theme = LocalAppTheme.current
    Column(modifier) {
        Text(name, color = theme.primaryTextColor, style = Type.headline)
        if (!LocalApp.current.strings.isPunjabi && !gurmukhi.isNullOrEmpty()) {
            Text(ReaderLogic.displayGurmukhi(gurmukhi), color = theme.secondaryTextColor, fontFamily = SantLipi, fontSize = 16.sp, lineHeight = 27.sp)
        }
    }
}

/** One choice of a few, side by side: a row of equal boxes with the chosen one filled. */
@Composable
fun <T> Segments(options: List<Pair<T, String>>, chosen: T, modifier: Modifier = Modifier, onChoose: (T) -> Unit) {
    val theme = LocalAppTheme.current
    // At large text sizes the words don't fit side by side, so they go one under the other.
    if (LocalDensity.current.fontScale >= 1.4f) return Column(modifier.selectableGroup()) {
        for ((value, label) in options) ChoiceRow(label, chosen = value == chosen) { onChoose(value) }
    }
    Row(modifier.fillMaxWidth().height(IntrinsicSize.Min).clip(RoundedCornerShape(8.dp)).background(theme.cardBackgroundColor).selectableGroup()) {
        for ((value, label) in options) {
            val on = value == chosen
            val fill by animateColorAsState(if (on) theme.accentColor else Color.Transparent, label = "segment")
            Box(
                Modifier.weight(1f).fillMaxHeight().background(fill).selectable(on, role = Role.RadioButton) { onChoose(value) }
                    .heightIn(min = 48.dp).padding(horizontal = 4.dp, vertical = 8.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(label, color = if (on) theme.onAccentColor else theme.secondaryTextColor, style = Type.subheadline,
                    fontWeight = if (on) FontWeight.SemiBold else FontWeight.Normal, textAlign = TextAlign.Center)
            }
        }
    }
}

/** A switch with its name and, when it helps, what it does. The whole row is the button. */
@Composable
fun ToggleRow(title: String, detail: String? = null, checked: Boolean, onChange: (Boolean) -> Unit) {
    val theme = LocalAppTheme.current
    Row(Modifier.fillMaxWidth().toggleable(checked, role = Role.Switch, onValueChange = onChange).heightIn(min = 48.dp).padding(vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f).padding(end = 12.dp)) {
            Text(title, color = theme.primaryTextColor, style = Type.subheadline, fontWeight = FontWeight.SemiBold)
            if (detail != null) Text(detail, color = theme.secondaryTextColor, style = Type.caption)
        }
        Switch(checked, onCheckedChange = null)
    }
}

/** One of a list of choices, with a round mark. */
@Composable
fun ChoiceRow(title: String, detail: String? = null, chosen: Boolean, onChoose: () -> Unit) {
    val theme = LocalAppTheme.current
    Row(Modifier.fillMaxWidth().selectable(chosen, role = Role.RadioButton, onClick = onChoose).heightIn(min = 48.dp).padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically) {
        RadioButton(chosen, onClick = null, colors = RadioButtonDefaults.colors(theme.accentColor, theme.secondaryTextColor))
        Column(Modifier.weight(1f).padding(start = 12.dp)) {
            Text(title, color = theme.primaryTextColor, style = Type.subheadline, fontWeight = FontWeight.SemiBold)
            if (detail != null) Text(detail, color = theme.secondaryTextColor, style = Type.caption)
        }
    }
}

/** The four tradition lengths with what each means. */
@Composable
fun TraditionLengthPicker() {
    val settings = LocalApp.current.settings
    Column(Modifier.selectableGroup()) {
        for (length in TraditionLength.entries) {
            ChoiceRow(tr(length.label), tr(length.detail), settings.traditionLength == length) { settings.traditionLength = length }
        }
    }
}
