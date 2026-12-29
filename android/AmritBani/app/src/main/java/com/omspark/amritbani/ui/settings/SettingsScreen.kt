package com.omspark.amritbani.ui.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.BuildConfig
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.state.AppSettings
import com.omspark.amritbani.theme.AppTheme
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.CardDivider
import com.omspark.amritbani.ui.CardRow
import com.omspark.amritbani.ui.CardSection
import com.omspark.amritbani.ui.ChoiceRow
import com.omspark.amritbani.ui.Gear
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalLibrary
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.Segments
import com.omspark.amritbani.ui.ToggleRow
import com.omspark.amritbani.ui.TraditionLengthPicker
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.tr
import kotlin.math.roundToInt

/**
 * Settings, as iOS's SettingsView: the app's language, the theme and text size, what shows under each line, the
 * translation, the tradition length, and the way to Downloads, Family voices, About and Help.
 */
@Composable
fun SettingsScreen() {
    val app = LocalApp.current
    val settings = app.settings
    AppScreen(tr("Settings"), Gear.None) { padding ->
        ScrollingPage(padding, 20.dp) {
            Section(tr("Language"), spoken = tr("Language")) {
                // Each language named in itself, so someone who reads only that one finds it.
                Segments(listOf("en" to "English", "pa" to "ਪੰਜਾਬੀ", "hi" to "हिन्दी"), app.strings.language, onChoose = app::changeLanguage)
            }
            PageDivider()
            Section(tr("Theme")) { ThemePicker(settings) }
            PageDivider()
            Section(tr("Font size")) { FontSize(settings) }
            PageDivider()
            ToggleRow(tr("Highlight each word"), tr("While the paath plays"), settings.highlightWords) { settings.highlightWords = it }
            PageDivider()
            Section(tr("Under each line")) {
                ToggleRow(tr("Roman letters"), tr("Gurbani in Roman letters"), settings.showRoman) { settings.showRoman = it }
                ToggleRow(tr("Hindi letters"), tr("Gurbani in Hindi letters"), settings.showHindi) { settings.showHindi = it }
                ToggleRow(tr("Word meanings"), tr("Punjabi meanings of each word"), settings.showWordMeanings) { settings.showWordMeanings = it }
                ToggleRow(tr("Pause marks"), tr("Colored words show where to pause"), settings.showVisraam) { settings.showVisraam = it }
            }
            PageDivider()
            Section(tr("Translation")) { TranslationChoice(settings) }
            PageDivider()
            Section(tr("Tradition length")) {
                Text(tr("Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti are read at different lengths in different traditions. This sets both the text and the recording."),
                    color = LocalAppTheme.current.secondaryTextColor, style = Type.caption)
                TraditionLengthPicker()
            }
            CardSection {
                ScreenRow(tr("Downloads"), tr("Keep reciters and whole books on this %@", deviceName()), Route.Downloads)
                CardDivider()
                // Shown once there's one: they're added from a bani's voice choice.
                if (app.family.recordings.isNotEmpty()) {
                    ScreenRow(tr("Family voices"), tr("Recordings your family made"), Route.FamilyVoices)
                    CardDivider()
                }
                ScreenRow(tr("About AmritBani"), tr("Credits, sources and privacy"), Route.About)
                CardDivider()
                ScreenRow(tr("Help"), tr("How each part of the app works"), Route.Help)
                if (BuildConfig.DEBUG) {
                    CardDivider()
                    ScreenRow(tr("Character check"), tr("Every character in the text, drawn in Sant Lipi"), Route.CharacterCheck)
                }
            }
        }
    }
}

/** The four themes, each drawn in its own colors. */
@Composable
private fun ThemePicker(settings: AppSettings) {
    // One column at the largest text sizes, so a name like Parchment isn't broken across lines.
    val columns = if (LocalDensity.current.fontScale > 1.6f) 1 else 2
    Column(Modifier.selectableGroup(), Arrangement.spacedBy(12.dp)) {
        for (row in AppTheme.all.chunked(columns)) Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            for (theme in row) ThemeTile(theme, Modifier.weight(1f)) { settings.selectedTheme = theme.name }
        }
    }
}

@Composable
private fun ThemeTile(theme: AppTheme, modifier: Modifier, onChoose: () -> Unit) {
    val current = LocalAppTheme.current
    val chosen = theme.name == current.name
    val shape = RoundedCornerShape(8.dp)
    val name = when (theme.name) {
        "sattva" -> tr("Sattva")
        "dusk" -> tr("Dusk")
        "lotus" -> tr("Lotus")
        else -> tr("Parchment")
    }
    val label = tr("%@ theme", name)
    Column(modifier.clip(shape).selectable(chosen, role = Role.RadioButton, onClick = onChoose).clearAndSetSemantics { contentDescription = label },
        horizontalAlignment = Alignment.CenterHorizontally) {
        Column(
            Modifier.fillMaxWidth().heightIn(min = 60.dp).background(theme.backgroundColor, shape)
                .border(2.dp, if (chosen) theme.accentColor else Color.Transparent, shape).padding(vertical = 6.dp),
            Arrangement.Center, Alignment.CenterHorizontally,
        ) {
            Text("ੴ", color = theme.primaryTextColor, fontFamily = SantLipi, fontSize = 22.sp, lineHeight = 38.sp)
            Box(Modifier.size(30.dp, 3.dp).background(theme.accentColor, RoundedCornerShape(2.dp)))
        }
        Text(name, Modifier.padding(vertical = 8.dp), color = if (chosen) current.accentColor else current.secondaryTextColor, style = Type.caption)
    }
}

/** The Gurbani's text size, with a line to see it on. */
@Composable
private fun FontSize(settings: AppSettings) {
    val theme = LocalAppTheme.current
    val points = settings.fontSize.roundToInt()
    val label = tr("Font size")
    val value = tr("%lld points", points)
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        SampleLetter(15)
        Slider(
            settings.fontSize, onValueChange = { settings.fontSize = it.roundToInt().toFloat() },
            Modifier.weight(1f).semantics { contentDescription = label; stateDescription = value },
            valueRange = AppSettings.FONT_SIZES, steps = 17,                // whole points, 16 to 34
            colors = SliderDefaults.colors(activeTickColor = Color.Transparent, inactiveTickColor = Color.Transparent),
        )
        SampleLetter(30)
    }
    Text(ReaderLogic.keepingDandasAttached("ਆਦਿ ਸਚੁ ਜੁਗਾਦਿ ਸਚੁ ॥"), color = theme.primaryTextColor, fontFamily = SantLipi,
        fontSize = points.sp, lineHeight = (points * 1.8f).sp)
    Text(tr("Preview at %lld points", points), color = theme.secondaryTextColor, style = Type.caption)
}

/** ੳ, small or large, at the ends of the slider. Not read out. */
@Composable
private fun SampleLetter(size: Int) = Text("ੳ", Modifier.clearAndSetSemantics {}, color = LocalAppTheme.current.secondaryTextColor,
    fontFamily = SantLipi, fontSize = size.sp, lineHeight = (size * 1.7f).sp)

/** The translation's language, and its translator when there's more than one. */
@Composable
private fun TranslationChoice(settings: AppSettings) {
    val language = settings.translationLanguage
    val translators = LocalLibrary.current.translatorOptions(language)
    val chosen = settings.preferredTranslators[language] ?: translators.firstOrNull()?.first
    Segments(listOf("en" to tr("English"), "hi" to tr("Hindi"), "pu" to tr("Punjabi"), "" to tr("None")), language) { settings.translationLanguage = it }
    if (translators.size > 1) Column(Modifier.selectableGroup()) {
        Text(tr("Translator"), Modifier.padding(top = 8.dp).semantics { heading() }, color = LocalAppTheme.current.primaryTextColor, style = Type.subheadline)
        for ((key, name) in translators) {
            ChoiceRow(tr(name), chosen = key == chosen) { settings.preferredTranslators = settings.preferredTranslators + (language to key) }
        }
    }
}

/** A row that opens another screen, with what's there under its name. */
@Composable
private fun ScreenRow(title: String, detail: String, route: Route) {
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    CardRow({ navigator.open(route) }) {
        Column(Modifier.weight(1f)) {
            Text(title, color = theme.primaryTextColor, style = Type.headline)
            Text(detail, color = theme.secondaryTextColor, style = Type.caption)
        }
    }
}

// Shared by the screens of text: Settings, About and Help.

/** A page that scrolls, at most 720 dp wide. */
@Composable
internal fun ScrollingPage(padding: PaddingValues, spacing: Dp, content: @Composable ColumnScope.() -> Unit) {
    Box(Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()), contentAlignment = Alignment.TopCenter) {
        Column(Modifier.widthIn(max = 720.dp).fillMaxWidth().padding(16.dp), Arrangement.spacedBy(spacing), content = content)
    }
}

/** A part of a page under its heading. [spoken]: what the screen reader says for the heading, when that needs more. */
@Composable
internal fun Section(title: String, spoken: String? = null, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) {
        Text(title, Modifier.semantics { heading(); if (spoken != null) contentDescription = spoken }, color = LocalAppTheme.current.primaryTextColor, style = Type.headline)
        content()
    }
}

@Composable
internal fun PageDivider() = HorizontalDivider(color = LocalAppTheme.current.secondaryTextColor.copy(alpha = 0.3f))
