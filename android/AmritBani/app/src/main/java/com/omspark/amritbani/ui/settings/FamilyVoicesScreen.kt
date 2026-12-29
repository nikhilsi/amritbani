package com.omspark.amritbani.ui.settings

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.icu.text.MeasureFormat
import android.icu.util.Measure
import android.icu.util.MeasureUnit
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Pause
import androidx.compose.material.icons.outlined.PlayArrow
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.CardDivider
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.CardRow
import com.omspark.amritbani.ui.CardSection
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.tr
import java.io.File
import java.util.Locale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Settings, Family voices: every family recording with its voice and bani, to listen to, share or remove. */
@Composable
fun FamilyVoicesScreen() {
    val app = LocalApp.current
    var removing by remember { mutableStateOf<FamilyVoices.Recording?>(null) }
    AppScreen(tr("Family voices")) { padding ->
        CardList(padding) {
            item {
                CardSection(footer = tr("Family voices stay on this %@. Share one to keep a copy.", deviceName())) {
                    app.family.recordings.sortedWith(compareBy({ it.name }, { it.added })).forEachIndexed { i, r ->
                        if (i > 0) CardDivider()
                        RecordingRow(r, onRemove = { removing = r })
                    }
                }
            }
        }
    }
    removing?.let { r ->
        RemoveQuestion(tr("Remove %@'s recording of %@? It's deleted from this %@.", r.name, app.recordings.name(r.bani), deviceName()), onClose = { removing = null }) {
            // One that's playing or waiting in a set stops first, so the player never reads a deleted file.
            if (app.playback.items.any { it.track.track == r.track }) app.playback.stop()
            app.family.remove(r.track)
        }
    }
}

@Composable
private fun RecordingRow(r: FamilyVoices.Recording, onRemove: () -> Unit) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val bani = app.recordings.name(r.bani)
    val playing = app.playback.isPlaying && app.playback.now?.track?.track == r.track
    var menu by remember { mutableStateOf(false) }

    CardRow(chevron = false) {
        Column(Modifier.weight(1f).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(2.dp)) {
            Text(r.name, color = theme.primaryTextColor, style = Type.headline)
            Text(tr("%@ · %@", bani, length(r.duration, LocalConfiguration.current.locales[0])), color = theme.secondaryTextColor, style = Type.caption)
        }
        Box {
            // Named for the bani too: one person's recordings differ by it.
            IconButton({ menu = true }) { Icon(Icons.Filled.MoreVert, "${r.name}, $bani", tint = theme.accentColor) }
            DropdownMenu(menu, onDismissRequest = { menu = false }, containerColor = theme.cardBackgroundColor) {
                @Composable fun entry(label: String, icon: ImageVector, onClick: () -> Unit) = DropdownMenuItem(
                    text = { Text(label, color = theme.primaryTextColor) }, onClick = { menu = false; onClick() },
                    leadingIcon = { Icon(icon, null, tint = theme.accentColor) })
                if (playing) entry(tr("Pause"), Icons.Outlined.Pause, app.playback::pause)
                else entry(tr("Play"), Icons.Outlined.PlayArrow) { scope.launch { listen(app, r) } }
                app.family.file(r.track)?.let { file -> entry(tr("Share"), Icons.Outlined.Share) { share(context, file) } }
                entry(tr("Remove"), Icons.Outlined.Delete, onRemove)
            }
        }
    }
}

/** Plays a recording from its bani's saved place, as the bani's own Play does, so listening here never loses it. */
private suspend fun listen(app: AmritBaniApp, r: FamilyVoices.Recording) {
    val playback = app.playback
    if (playback.now?.track?.track == r.track) return playback.play()
    val track = app.family.tracks.firstOrNull { it.track == r.track } ?: return
    val timing = withContext(Dispatchers.IO) { app.recordings.timing(r.track) }
    if (playback.now?.baniId == r.bani) playback.saveNow()          // from where it is now, not 5 seconds ago
    val startAt = playback.places.bani(r.bani)?.let { PlaybackLogic.resumeTime(it, r.track, timing) } ?: 0.0
    playback.load(track, app.data.audio.baseUrl, timing, r.bani, app.recordings.name(r.bani), startAt, autoplay = true)
}

/** Sends the recording itself, through whatever app is chosen. */
private fun share(context: Context, file: File) {
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
    val send = Intent(Intent.ACTION_SEND).setType("audio/mp4").putExtra(Intent.EXTRA_STREAM, uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    send.clipData = ClipData.newRawUri(null, uri)
    context.startActivity(Intent.createChooser(send, null))
}

/** "5m 20s" or "1h 5m", in the app's language. */
private fun length(seconds: Double, locale: Locale): String {
    val s = seconds.toLong()
    val parts = if (s >= 3600) listOf(s / 3600 to MeasureUnit.HOUR, s % 3600 / 60 to MeasureUnit.MINUTE)
        else listOf(s / 60 to MeasureUnit.MINUTE, s % 60 to MeasureUnit.SECOND)
    val measures = parts.filter { it.first > 0 }.map { (n, unit) -> Measure(n, unit) }
    return MeasureFormat.getInstance(locale, MeasureFormat.FormatWidth.NARROW).formatMeasures(*measures.toTypedArray())
}
