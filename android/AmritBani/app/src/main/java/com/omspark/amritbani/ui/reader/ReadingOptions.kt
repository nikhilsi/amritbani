package com.omspark.amritbani.ui.reader

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.omspark.amritbani.data.Line
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.state.AppSettings
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.ChoiceRow
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalLibrary
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.Segments
import com.omspark.amritbani.ui.ToggleRow
import com.omspark.amritbani.ui.TraditionLengthPicker
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.tr

/** What a reading screen's Options panel shows. */
class ReadingOptions(
    /** The lines on screen: the translator choice lists only translators these lines have. */
    val lines: List<Line>,
    val voice: Int? = null,
    val voices: List<VoiceChoice> = emptyList(),
    val onChooseVoice: (Int) -> Unit = {},
    val showsLength: Boolean = false,
    /** Add a family voice, on a bani. It works on banis with no recording too. */
    val onAddFamilyVoice: (() -> Unit)? = null,
)

/**
 * A reading screen's options in one place, under the gear: the voice, the letters and translation under each line, the
 * text size and, where a bani's length varies, the length.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ReadingOptionsSheet(options: ReadingOptions, onClose: () -> Unit) {
    val app = LocalApp.current
    val settings = app.settings
    val theme = LocalAppTheme.current
    val library = LocalLibrary.current
    val navigator = LocalNavigator.current
    val language = settings.translationLanguage
    val present = ReaderLogic.translatorKeys(options.lines, language)
    val translators = library.translatorOptions(language).filter { it.first in present }
    val preferred = settings.preferredTranslators[language]
    val translator = translators.firstOrNull { it.first == preferred }?.first ?: translators.firstOrNull()?.first

    ModalBottomSheet(onClose, containerColor = theme.backgroundColor) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 24.dp)) {
            Text(tr("Options"), Modifier.fillMaxWidth().semantics { heading() }, color = theme.primaryTextColor, style = Type.title)
            if (options.voices.size > 1 || options.onAddFamilyVoice != null) Section(tr("Voice")) {
                if (options.voices.size > 1) for (v in options.voices) {
                    ChoiceRow(tr(v.name), chosen = v.id == options.voice) { options.onChooseVoice(v.id) }
                }
                options.onAddFamilyVoice?.let { add ->
                    TextButton({ onClose(); add() }) {
                        Icon(Icons.Filled.Add, null, tint = theme.accentColor)
                        Text(tr("Add a family voice"), Modifier.padding(start = 12.dp), color = theme.primaryTextColor, style = Type.subheadline)
                    }
                }
            }
            Section(tr("Under each line")) {
                ToggleRow(tr("Roman letters"), checked = settings.showRoman) { settings.showRoman = it }
                ToggleRow(tr("Hindi letters"), checked = settings.showHindi) { settings.showHindi = it }
                ToggleRow(tr("Word meanings (Punjabi)"), checked = settings.showWordMeanings) { settings.showWordMeanings = it }
                ToggleRow(tr("Pause marks"), checked = settings.showVisraam) { settings.showVisraam = it }
            }
            Section(tr("Translation")) {
                Segments(listOf("en" to tr("English"), "hi" to tr("Hindi"), "pu" to tr("Punjabi"), "" to tr("None")), language) { settings.translationLanguage = it }
                if (translators.size > 1) for ((key, name) in translators) {
                    ChoiceRow(tr(name), chosen = key == translator) { settings.preferredTranslators = settings.preferredTranslators + (language to key) }
                }
            }
            Section(tr("Text size")) {
                Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
                    SizeButton(false, settings.fontSize > AppSettings.FONT_SIZES.start) { settings.changeFontSize(-2f) }
                    SizeButton(true, settings.fontSize < AppSettings.FONT_SIZES.endInclusive) { settings.changeFontSize(2f) }
                }
            }
            if (options.showsLength) Section(tr("Length")) { TraditionLengthPicker() }
            TextButton({ onClose(); navigator.open(Route.Settings) }, Modifier.padding(top = 8.dp).heightIn(min = 48.dp)) {
                Text(tr("All settings"), color = theme.accentColor, style = Type.headline)
            }
        }
    }
}

@Composable
private fun SizeButton(larger: Boolean, enabled: Boolean, onClick: () -> Unit) {
    val theme = LocalAppTheme.current
    val color = if (enabled) theme.primaryTextColor else theme.secondaryTextColor.copy(alpha = 0.5f)
    TextButton(onClick, Modifier.heightIn(min = 48.dp), enabled) {
        Icon(if (larger) Icons.Filled.Add else Icons.Filled.Remove, null, tint = color)
        Text(tr(if (larger) "Larger" else "Smaller"), Modifier.padding(start = 8.dp), color = color, style = Type.subheadline)
    }
}

@Composable
private fun Section(title: String, content: @Composable () -> Unit) {
    Column(Modifier.fillMaxWidth().padding(top = 20.dp).selectableGroup()) {
        Text(title, Modifier.padding(bottom = 6.dp).semantics { heading() }, color = LocalAppTheme.current.accentColor, style = Type.footnote, fontWeight = FontWeight.SemiBold)
        content()
    }
}
