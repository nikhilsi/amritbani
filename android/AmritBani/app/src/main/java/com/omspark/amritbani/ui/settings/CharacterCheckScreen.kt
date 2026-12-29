package com.omspark.amritbani.ui.settings

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.data.CharEntry
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.Spinner
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.cardItems
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.tr

/**
 * The font check, in debug builds: every character in the Gurbani text, drawn in Sant Lipi, rarest first, each with a
 * line where it appears. A missing one shows as an empty box or a question mark.
 */
@Composable
fun CharacterCheckScreen() {
    val app = LocalApp.current
    val entries by loaded { app.data.charset().sortedBy { it.count } }
    AppScreen(tr("Character check")) { padding ->
        val list = entries ?: return@AppScreen Spinner(Modifier.padding(padding))
        CardList(padding) {
            item {
                Text(tr("%lld %@ in the text. Rarest first. Each line below the character is where it first appears.", list.size, if (list.size == 1) "character" else "characters"),
                    Modifier.padding(16.dp), color = LocalAppTheme.current.secondaryTextColor, style = Type.footnote)
            }
            cardItems(list, key = { it.cp }) { Entry(it) }
        }
    }
}

@Composable
private fun Entry(entry: CharEntry) {
    val theme = LocalAppTheme.current
    Column(Modifier.fillMaxWidth().padding(16.dp), Arrangement.spacedBy(8.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.sizeIn(64.dp, 64.dp).background(theme.backgroundColor, RoundedCornerShape(8.dp)), Alignment.Center) {
                Text(glyph(entry.char), color = theme.primaryTextColor, fontFamily = SantLipi, fontSize = 40.sp, lineHeight = 68.sp)
            }
            Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                val name = entry.name.lowercase().split(" ").joinToString(" ") { word -> word.replaceFirstChar { it.uppercase() } }
                Text("${entry.cp}  $name", color = theme.primaryTextColor, style = Type.caption, fontFamily = FontFamily.Monospace)
                Text(if (entry.count == 1) tr("1 use") else tr("%lld uses", entry.count),
                    color = if (entry.count < 50) theme.accentColor else theme.secondaryTextColor, style = Type.caption)
            }
        }
        // As the readers draw it.
        Text(ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(entry.exampleText)), color = theme.primaryTextColor,
            fontFamily = SantLipi, fontSize = 22.sp, lineHeight = 38.sp)
        Text(place(entry), color = theme.secondaryTextColor, style = Type.caption)
    }
}

/** Where the line is. One in neither book is only in a bani, so that's named. */
@Composable
private fun place(entry: CharEntry): String = when (entry.exampleSource) {
    "G" -> tr("Sri Guru Granth Sahib Ji, Ang %@", entry.examplePage)
    "D" -> tr("Dasam Granth, page %@", entry.examplePage)
    else -> LocalApp.current.recordings.name(entry.examplePage)
}

/** A mark such as a vowel sign has no width of its own, so it's shown on a dotted circle, as type specimens do. */
private fun glyph(char: String): String = when (Character.getType(char.codePointAt(0)).toByte()) {
    Character.NON_SPACING_MARK, Character.COMBINING_SPACING_MARK, Character.ENCLOSING_MARK -> "\u25CC$char"
    else -> char
}
