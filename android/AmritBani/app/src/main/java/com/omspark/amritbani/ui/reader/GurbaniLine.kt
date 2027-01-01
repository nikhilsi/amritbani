package com.omspark.amritbani.ui.reader

import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.HeartBroken
import androidx.compose.material.icons.outlined.PlayArrow
import androidx.compose.material.icons.outlined.RadioButtonChecked
import androidx.compose.material.icons.outlined.School
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.data.Line
import com.omspark.amritbani.data.Library
import com.omspark.amritbani.logic.LitWord
import com.omspark.amritbani.logic.ReaderItem
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.logic.ReaderLogic.Script
import com.omspark.amritbani.state.AppSettings
import com.omspark.amritbani.theme.AppTheme
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalLibrary
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.tr

/** How the line shows the recitation. */
enum class LineMark {
    NONE,
    /** Being recited: the theme's highlight, with a bar in the margin so it never relies on color alone. */
    LIT,
    /** Playing, but its timing didn't pass the check: only a muted bar, so it claims no more than the timing knows. */
    MARKED,
}

/** What a tap and touch-and-hold on a line do. Null where there's nothing to play, to learn or to record. */
class LineActions(val place: String, val onPlay: (() -> Unit)? = null, val onLearn: (() -> Unit)? = null, val onRecord: (() -> Unit)? = null)

/**
 * One line of Gurbani: the Gurmukhi first, in Sant Lipi, then the letters and translation chosen in Settings. Headings
 * are centered. [litWord] is read only by the lit line, so a new word redraws that one line and not the whole page.
 */
@Composable
fun GurbaniLine(item: ReaderItem, actions: LineActions, modifier: Modifier = Modifier, mark: LineMark = LineMark.NONE, litWord: () -> LitWord? = { null }) {
    val app = LocalApp.current
    val settings = app.settings
    val theme = LocalAppTheme.current
    val library = LocalLibrary.current
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val line = item.line
    val size = settings.fontSize
    val lit = mark == LineMark.LIT
    var menu by remember { mutableStateOf(false) }

    fun openMenu() {
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        menu = true
    }

    val translation = shownTranslation(line, settings, library)?.text
    val word = if (lit && settings.highlightWords) litWord() else null
    // The Roman and Hindi letters and the word meanings: on the highlight the secondary color is too faint in three
    // themes, so there they take the primary one.
    val under = if (lit) theme.primaryTextColor else theme.secondaryTextColor
    val align = if (item.heading) TextAlign.Center else TextAlign.Start

    val spoken = listOf(line.r, translation ?: "").filter { it.isNotEmpty() }.joinToString(". ")
    val playLabel = tr("Play from this line")
    val learnLabel = tr("Learn from here")
    val recordLabel = tr("Record this shabad")
    val favoriteLabel = tr(if (settings.isFavorite(line.id)) "Remove from Favorites" else "Add to Favorites")
    val shareLabel = tr("Share")
    fun share() = ShareCard.share(context, app, line, actions.place, library, theme)

    Box(modifier.padding(top = (if (item.shabadBreak) size * 1.3f else size * 0.7f).dp)) {
        Column(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp))
                .then(
                    if (actions.onPlay != null) Modifier.combinedClickable(onLongClick = ::openMenu, onClick = actions.onPlay)
                    // Nothing to play: a tap does nothing, and a screen reader isn't told it does.
                    else Modifier.pointerInput(Unit) { detectTapGestures(onLongPress = { openMenu() }) }
                )
                .background(if (lit) theme.highlightColor else Color.Transparent)
                .drawBehind {
                    if (mark == LineMark.NONE) return@drawBehind
                    drawRoundRect(if (lit) theme.highlightBarColor else theme.secondaryTextColor, Offset(0f, 6.dp.toPx()),
                        Size((if (lit) 4 else 2).dp.toPx(), this.size.height - 12.dp.toPx()), CornerRadius(2.dp.toPx()))
                }
                .padding(horizontal = 10.dp, vertical = 6.dp)
                .testTag("gurbani.line")
                .clearAndSetSemantics {
                    if (spoken.isEmpty()) hideFromAccessibility()       // the ❁ separators
                    contentDescription = spoken
                    if (item.heading) heading()
                    if (mark != LineMark.NONE) selected = true
                    actions.onPlay?.let { play -> onClick(playLabel) { play(); true } }
                    customActions = listOfNotNull(
                        actions.onLearn?.let { learn -> CustomAccessibilityAction(learnLabel) { learn(); true } },
                        actions.onRecord?.let { record -> CustomAccessibilityAction(recordLabel) { record(); true } },
                        CustomAccessibilityAction(favoriteLabel) { settings.toggleFavorite(line.id); true },
                        CustomAccessibilityAction(shareLabel) { share(); true },
                    )
                },
            verticalArrangement = Arrangement.spacedBy((size * 0.22f).dp),
            horizontalAlignment = if (item.heading) Alignment.CenterHorizontally else Alignment.Start,
        ) {
            val gurmukhiSize = if (item.heading) size * 0.9f else size
            Text(gurmukhi(line, settings, theme, word), color = theme.primaryTextColor, fontFamily = SantLipi,
                fontWeight = if (item.heading) FontWeight.Medium else FontWeight.Normal, fontSize = gurmukhiSize.sp,
                lineHeight = (gurmukhiSize * 1.8f).sp, textAlign = align)
            if (settings.showRoman && line.r.isNotEmpty()) {
                Text(underLine(line, line.r, Script.ROMAN, theme, word), color = under, fontSize = (size * 0.7f).sp, lineHeight = (size * 0.95f).sp, textAlign = align)
            }
            if (settings.showHindi && line.h.isNotEmpty()) {
                Text(underLine(line, line.h, Script.HINDI, theme, word), color = under, fontSize = (size * 0.72f).sp, lineHeight = (size * 1.1f).sp, textAlign = align)
            }
            if (translation != null) {
                Text(ReaderLogic.displayGurmukhi(translation), color = theme.primaryTextColor, fontSize = (size * 0.74f).sp,
                    lineHeight = (size * 1.08f).sp, textAlign = align)
            }
            if (settings.showWordMeanings && !line.pm.isNullOrEmpty()) {
                Text(ReaderLogic.displayGurmukhi(line.pm), color = under, fontFamily = SantLipi, fontSize = (size * 0.66f).sp,
                    lineHeight = (size * 1.12f).sp, textAlign = align)
            }
        }
        DropdownMenu(menu, onDismissRequest = { menu = false }, containerColor = theme.cardBackgroundColor) {
            @Composable fun entry(label: String, icon: ImageVector, onClick: () -> Unit) = DropdownMenuItem(
                text = { Text(label, color = theme.primaryTextColor) }, onClick = { menu = false; onClick() },
                leadingIcon = { Icon(icon, null, tint = theme.accentColor) })
            actions.onPlay?.let { entry(playLabel, Icons.Outlined.PlayArrow, it) }
            actions.onLearn?.let { entry(learnLabel, Icons.Outlined.School, it) }
            actions.onRecord?.let { entry(recordLabel, Icons.Outlined.RadioButtonChecked, it) }
            entry(favoriteLabel, if (settings.isFavorite(line.id)) Icons.Outlined.HeartBroken else Icons.Outlined.FavoriteBorder) { settings.toggleFavorite(line.id) }
            entry(shareLabel, Icons.Outlined.Share, ::share)
        }
    }
}

fun shownTranslation(line: Line, settings: AppSettings, library: Library): ReaderLogic.Translation? =
    ReaderLogic.shownTranslation(line, settings.translationLanguage, settings.preferredTranslators) { l -> library.translatorOptions(l).map { it.first } }

/**
 * The Gurmukhi with its pause marks: the word before a main pause in the bar color, the word before a light one in the
 * secondary color. The word being recited is drawn in the page's color on the bar's color.
 */
private fun gurmukhi(line: Line, settings: AppSettings, theme: AppTheme, word: LitWord?): AnnotatedString {
    val shown = ReaderLogic.displayGurmukhi(line.g)
    val pauses = line.v.takeIf { settings.showVisraam }
    val words = ReaderLogic.words(shown, pauses)
    val litAt = litPosition(line, words.map { it.text }, Script.GURMUKHI, word)
    if (pauses == null && litAt == null) return AnnotatedString(ReaderLogic.keepingDandasAttached(shown))
    return buildAnnotatedString {
        for ((i, w) in words.withIndex()) {
            if (i > 0) append(ReaderLogic.space(w.text))
            val style = when {
                i == litAt -> litStyle(theme)
                w.pause == ReaderLogic.Pause.MAIN -> SpanStyle(theme.highlightBarColor)
                w.pause == ReaderLogic.Pause.LIGHT -> SpanStyle(theme.secondaryTextColor)
                else -> SpanStyle()
            }
            withStyle(style) { append(ReaderLogic.unbroken(w.text)) }
        }
    }
}

/** The Roman or Hindi letters, with the word being recited lit when its words line up with the Gurmukhi's. */
private fun underLine(line: Line, text: String, script: Script, theme: AppTheme, word: LitWord?): AnnotatedString {
    val words = ReaderLogic.splitWords(text)
    val litAt = litPosition(line, words, script, word) ?: return AnnotatedString(text)
    return buildAnnotatedString {
        for ((i, w) in words.withIndex()) {
            if (i > 0) append(" ")
            if (i == litAt) withStyle(litStyle(theme)) { append(w) } else append(w)
        }
    }
}

private fun litStyle(theme: AppTheme) = SpanStyle(color = theme.backgroundColor, background = theme.highlightBarColor)

/**
 * Which of these words to light, or null: only when the recording has as many word times as the line has spoken
 * Gurmukhi words, and this script's words line up with them too.
 */
private fun litPosition(line: Line, words: List<String>, script: Script, word: LitWord?): Int? {
    if (word == null) return null
    val spoken = ReaderLogic.spokenWordIndices(ReaderLogic.splitWords(line.g), Script.GURMUKHI).size
    if (word.count != spoken) return null
    return ReaderLogic.litWordPosition(words, script, word.index, word.count)
}
