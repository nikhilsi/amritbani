package com.omspark.amritbani.ui.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.LibraryBooks
import androidx.compose.material.icons.outlined.ArrowCircleDown
import androidx.compose.material.icons.outlined.BookmarkBorder
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.FormatColorText
import androidx.compose.material.icons.outlined.GraphicEq
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.MailOutline
import androidx.compose.material.icons.outlined.Mic
import androidx.compose.material.icons.outlined.Palette
import androidx.compose.material.icons.outlined.PauseCircle
import androidx.compose.material.icons.outlined.People
import androidx.compose.material.icons.outlined.PlayCircle
import androidx.compose.material.icons.outlined.RecordVoiceOver
import androidx.compose.material.icons.outlined.School
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.outlined.Speed
import androidx.compose.material.icons.outlined.Straighten
import androidx.compose.material.icons.outlined.SwapHoriz
import androidx.compose.material.icons.outlined.Translate
import androidx.compose.material.icons.outlined.WbTwilight
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.modelSize
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.tr

/** Settings, Help: how each part of the app works. A phone too small for the speech features doesn't show theirs. */
@Composable
fun HelpScreen() {
    val hasSpeech = LocalApp.current.hasSpeech
    AppScreen(tr("Help")) { padding ->
        ScrollingPage(padding, 24.dp) {
            Text(tr("How AmritBani works"), Modifier.semantics { heading() }, color = LocalAppTheme.current.primaryTextColor, style = Type.title)
            Entry(Icons.Outlined.PlayCircle, tr("Following along"), tr("Open a bani or an ang and tap Play. The line being recited is highlighted. The page moves with it. Tap any line to play from there. Turn off Follow to read on your own. The highlight stops and the page stays still."))
            if (hasSpeech) {
                Entry(Icons.Outlined.GraphicEq, tr("Find by listening"), tr("Tap Find by listening on the home screen while kirtan is playing near you. After a few seconds AmritBani shows the shabads it may be. Tap the one being sung to open it. The first time, it downloads 128 MB over Wi-Fi.").replace("128 MB", modelSize()))
                Entry(Icons.Outlined.School, tr("Learn"), tr("Tap Learn near Play. Listen to a line, recite it, and see which words were right. Then say it once more from memory. Learn remembers where you stopped. To start anywhere, hold a line and choose Learn from here."))
                Entry(Icons.Outlined.RecordVoiceOver, tr("Family voices"), tr("In a bani, tap the voice name and choose Add a family voice. Record someone in your family, or choose a recording you have. AmritBani lights up each line as they recite."))
                Entry(Icons.Outlined.Mic, tr("My recordings"), tr("When Find by listening finds the shabad, tap Record. Or touch and hold a line on any page and tap Record this shabad. Your recordings are behind the heart at the top."))
            }
            Entry(Icons.Outlined.FormatColorText, tr("Highlight each word"), tr("While the paath plays, the word being recited is highlighted inside its line. You can turn this off in Settings."))
            Entry(Icons.Outlined.WbTwilight, tr("Sets"), tr("Morning plays Japji Sahib, Jaap Sahib, Tav-Prasad Savaiye, Chaupai Sahib and Anand Sahib one after another. Evening is Rehras Sahib. Night is Kirtan Sohila. For hard times has Dukh Bhanjani Sahib. For peace has Sukhmani Sahib."))
            Entry(Icons.AutoMirrored.Outlined.LibraryBooks, tr("The whole books"), tr("Play all on Sri Guru Granth Sahib Ji or the Dasam Granth starts a Sehaj Paath. Continue picks up at your ang and line. On any ang, Play starts from there. The page turns with the paath."))
            Entry(Icons.Outlined.People, tr("Reciters"), tr("Tap Voice under the player to choose another reciter. The gear at the top right has the same choice. AmritBani remembers it for each bani."))
            Entry(Icons.Outlined.Speed, tr("Speed"), tr("Tap 1x in the player. Choose any speed from 0.25x to 2x. The voice keeps its pitch."))
            Entry(Icons.Outlined.Translate, tr("Letters and translations"), tr("The gear on any bani or ang turns on Roman letters, Hindi letters and Punjabi word meanings. It also picks the translation. The choices are English, Hindi, Punjabi or none."))
            Entry(Icons.Outlined.PauseCircle, tr("Pause marks"), tr("Some words in the Gurmukhi are colored. They show where to pause when reading aloud. You can turn the colors off with the gear."))
            Entry(Icons.Outlined.Straighten, tr("Your tradition's length"), tr("Traditions recite Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti at different lengths. AmritBani starts with the SGPC length. Change it with the gear on the bani or in Settings."))
            Entry(Icons.Outlined.SwapHoriz, tr("Turning pages"), tr("On an ang or a Dasam Granth page, swipe sideways. You can also use the buttons at the bottom."))
            Entry(Icons.Outlined.Search, tr("Search"), tr("Tap the search bar on the home screen. Type the first letter of each word, like ssnh. You can also search Roman words or English. Search works without the internet."))
            Entry(Icons.Outlined.FavoriteBorder, tr("Favorites and sharing"), tr("Touch and hold any line. Add it to Favorites or share it as a picture. The heart at the top right opens your Favorites."))
            Entry(Icons.Outlined.CalendarMonth, tr("Today's Hukamnama"), tr("The home screen shows today's Hukamnama from Sri Harmandir Sahib. It follows the date in Amritsar. AmritBani keeps the last one. It shows without the internet too."))
            Entry(Icons.Outlined.ArrowCircleDown, tr("Without the internet"), tr("A recording is kept on your %@ after it first plays. It then plays without the internet. Downloads in Settings keeps a reciter or a whole book.", deviceName()))
            Entry(Icons.Outlined.BookmarkBorder, tr("Continue"), tr("AmritBani remembers your place in each bani, set and book. The home screen shows the last one under Continue."))
            Entry(Icons.Outlined.Home, tr("Going home"), tr("Tap the house at the top left of any screen."))
            Entry(Icons.Outlined.Palette, tr("Themes and text size"), tr("There are four themes. They are Sattva (light), Parchment (warm), Dusk (dark) and Lotus (saffron). Set the text size in Settings or with the gear. AmritBani also follows your %@'s text size.", deviceName()))
            Entry(Icons.Outlined.MailOutline, tr("Questions"), tr("Write to support@amritbani.app."))
        }
    }
}

/** One part of the app: its icon, its name and how it works, read out together. */
@Composable
private fun Entry(icon: ImageVector, title: String, text: String) {
    val theme = LocalAppTheme.current
    Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, Arrangement.spacedBy(14.dp)) {
        Icon(icon, null, Modifier.width(32.dp), tint = theme.accentColor)
        Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp)) {
            Text(title, color = theme.primaryTextColor, style = Type.headline)
            Text(text, color = theme.secondaryTextColor, style = Type.subheadline.copy(lineHeight = 23.sp))
        }
    }
}
