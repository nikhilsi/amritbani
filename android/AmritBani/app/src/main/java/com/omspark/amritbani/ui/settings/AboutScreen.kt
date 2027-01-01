package com.omspark.amritbani.ui.settings

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.OpenInNew
import androidx.compose.material.icons.filled.WaterDrop
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.BuildConfig
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.tr

/** Settings, About: the version, where the text, recitations and font come from, privacy, and how to write to us. */
@Composable
fun AboutScreen() {
    val version = LocalApp.current.data.version         // read before any screen shows
    AppScreen(tr("About")) { padding ->
        ScrollingPage(padding, 24.dp) {
            NameAndVersion()
            PageDivider()
            TextSection(tr("About"), tr("AmritBani is a free app for reading Gurbani while the paath plays. It has Sri Guru Granth Sahib Ji, the Dasam Granth and the daily banis. The line being recited is highlighted. There are no ads and no sign‑in. The app doesn't track you."))
            PageDivider()
            TextSection(tr("Gurbani text"), tr("The Gurbani text comes from BaniDB. So do the Roman and Hindi letters, the translations and the pause marks. BaniDB is the Khalis Foundation's Gurbani database. AmritBani keeps the text exactly as BaniDB has it. Some lines in BaniDB type a vowel mark in an older order. The app draws those marks where the font needs them. The text itself doesn't change.") +
                " " + tr("This copy was fetched on %@.", version.dataVersion))
            LinkRow(tr("BaniDB"), "https://www.banidb.com")
            PageDivider()
            TextSection(tr("Recitations"), tr("Bhai Rajinderpal Singh, Bhai Jarnail Singh, Bibi Indermohan Kaur and Giani Gurdev Singh recite the daily banis. Their recordings come from the Khalis Foundation. Master Darshan Singh Ji recites both books. His recordings come from archive.org. Prof Satnam Singh Sethi also recites Sri Guru Granth Sahib Ji. Bhai Manjit Singh Bedi sings Dukh Bhanjani Sahib. Their recordings come from SikhNet."))
            PageDivider()
            TextSection(tr("Font"), tr("Gurbani is set in Sant Lipi. Shabad OS made this font for Gurbani and shares it under the SIL Open Font License."))
            PageDivider()
            TextSection(tr("Privacy"), tr("AmritBani does not collect anything about you. Your settings, your place in each bani and your recordings stay on your %@. The app uses the internet for three things only: the reciters' recordings, today's Hukamnama, and the one-time download for Find by listening.", deviceName()))
            LinkRow(tr("Privacy policy"), "https://amritbani.app/privacy")
            PageDivider()
            LinkRow(tr("Write to us: support@amritbani.app"), "mailto:support@amritbani.app")
        }
    }
}

@Composable
private fun NameAndVersion() {
    val theme = LocalAppTheme.current
    val drop = with(LocalDensity.current) { 40.sp.toDp() }      // grows with the text under it
    Column(Modifier.fillMaxWidth().padding(vertical = 12.dp), Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
        Icon(Icons.Filled.WaterDrop, null, Modifier.size(drop), tint = theme.accentColor)
        Text("AmritBani", color = theme.primaryTextColor, fontFamily = FontFamily.Serif, fontWeight = FontWeight.Bold, fontSize = 24.sp, lineHeight = 30.sp)
        Text(ReaderLogic.displayGurmukhi("ਅੰਮ੍ਰਿਤ ਬਾਣੀ"), color = theme.secondaryTextColor, fontFamily = SantLipi, fontSize = 20.sp, lineHeight = 34.sp)
        Text(tr("Version %@ (%@)", BuildConfig.VERSION_NAME, BuildConfig.VERSION_CODE), color = theme.secondaryTextColor, style = Type.caption)
    }
}

@Composable
private fun TextSection(title: String, text: String) = Section(title) {
    Text(text, color = LocalAppTheme.current.secondaryTextColor, style = Type.subheadline.copy(lineHeight = 23.sp))
}

/** A row that opens a web page or an email. Nothing happens on a phone with no app for it. */
@Composable
private fun LinkRow(title: String, url: String) {
    val theme = LocalAppTheme.current
    val links = LocalUriHandler.current
    fun open() = try { links.openUri(url) } catch (_: IllegalArgumentException) {}
    Row(Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = ::open).heightIn(min = 48.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f), color = theme.accentColor, style = Type.subheadline)
        Icon(Icons.AutoMirrored.Outlined.OpenInNew, null, Modifier.padding(start = 8.dp).size(18.dp), tint = theme.accentColor)
    }
}
