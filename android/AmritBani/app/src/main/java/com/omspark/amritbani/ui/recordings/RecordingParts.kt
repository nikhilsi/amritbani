package com.omspark.amritbani.ui.recordings

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.icu.text.MeasureFormat
import android.icu.util.Measure
import android.icu.util.MeasureUnit
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.PlayCircle
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Edit
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.data.Strings
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.settings.RemoveQuestion
import com.omspark.amritbani.ui.tr
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

// What a recording shows, the same wherever one is (#804, docs/record-shabad-spec.md).

/** "6 min", or "45 sec" for a short one, in the app's language. In a sheet the screen's own locale is the phone's. */
@Composable
fun recordingLength(seconds: Double): String {
    val s = seconds.toLong()
    val parts = when {
        s >= 3600 -> listOf(Measure(s / 3600, MeasureUnit.HOUR), Measure(s % 3600 / 60, MeasureUnit.MINUTE))
        s >= 60 -> listOf(Measure(s / 60, MeasureUnit.MINUTE))
        else -> listOf(Measure(s, MeasureUnit.SECOND))
    }
    return MeasureFormat.getInstance(Strings.locale(LocalApp.current.strings.language), MeasureFormat.FormatWidth.SHORT)
        .formatMeasures(*parts.filter { it.number.toLong() > 0 || parts.size == 1 }.toTypedArray())
}

/** What there is to say about its lines, or null. */
@Composable
fun recordingStatus(r: FamilyVoices.Recording): String? = when {
    r.pending -> if (LocalApp.current.model.state == KirtanModelStore.State.Ready) tr("Getting the lines ready") else null
    (r.litShare ?: 1.0) < 0.5 -> tr("Some lines won't light up. The whole recording plays.")
    else -> null
}

/** What it's of: the bani's name, or the shabad's line it was recorded from. Its place is kept while that's read. */
@Composable
fun recordingTitle(r: FamilyVoices.Recording): String {
    val app = LocalApp.current
    val title by loaded(r, app.strings) { app.recordings.title(r) }
    return title ?: " "
}

/** The red dot of recording. */
@Composable
fun RecordDot(color: Color = RecordRed) = Box(Modifier.size(11.dp).clip(CircleShape).background(color))

/** The iPhone's own red. */
val RecordRed = Color(0xFFFF3B30)

/** A recording on its shabad's page: play, the name, how long it is, and its menu. */
@Composable
fun RecordingCard(r: FamilyVoices.Recording, modifier: Modifier = Modifier) {
    val theme = LocalAppTheme.current
    val navigator = LocalNavigator.current
    Row(modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(theme.cardBackgroundColor), verticalAlignment = Alignment.CenterVertically) {
        Row(
            Modifier.weight(1f).clickable(onClickLabel = tr("Play"), role = Role.Button) { navigator.open(Route.Recording(r.track, play = true)) }
                .heightIn(min = 56.dp).padding(start = 12.dp, top = 8.dp, bottom = 8.dp).testTag("recording.card"),
            Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
        ) {
            Icon(Icons.Filled.PlayCircle, null, Modifier.size(36.dp), tint = theme.accentColor)
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(r.name, color = theme.primaryTextColor, style = Type.headline)
                Text(recordingLength(r.duration), color = theme.secondaryTextColor, style = Type.footnote)
                recordingStatus(r)?.let { Text(it, color = theme.secondaryTextColor, style = Type.footnote) }
            }
        }
        RecordingMenu(r)
    }
}

/** Rename, Share and Remove, on every recording wherever it's shown. */
@Composable
fun RecordingMenu(r: FamilyVoices.Recording) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var open by remember { mutableStateOf(false) }
    var renaming by remember { mutableStateOf(false) }
    var removing by remember { mutableStateOf(false) }

    Box {
        // Named for what it's of too: one person's recordings differ by it.
        IconButton({ open = true }, Modifier.testTag("recording.menu")) { Icon(Icons.Filled.MoreVert, "${r.name}, ${recordingTitle(r)}", tint = theme.accentColor) }
        DropdownMenu(open, onDismissRequest = { open = false }, containerColor = theme.cardBackgroundColor) {
            @Composable fun entry(label: String, icon: ImageVector, onClick: () -> Unit) = DropdownMenuItem(
                text = { Text(label, color = theme.primaryTextColor) }, onClick = { open = false; onClick() },
                leadingIcon = { Icon(icon, null, tint = theme.accentColor) })
            entry(tr("Rename"), Icons.Outlined.Edit) { renaming = true }
            entry(tr("Share"), Icons.Outlined.Share) { scope.launch { share(context, app, r) } }
            entry(tr("Remove"), Icons.Outlined.Delete) { removing = true }
        }
    }
    if (renaming) RenameQuestion(r.name, onClose = { renaming = false }) { rename(app, r, it) }
    if (removing) RemoveQuestion(tr("Remove this recording? It's deleted from this %@.", deviceName()), onClose = { removing = false }) {
        // One that's playing or waiting in a set stops first, so the player never reads a deleted file.
        if (app.playback.items.any { it.track.track == r.track }) app.playback.stop()
        app.family.remove(r.track)
    }
}

@Composable
private fun RenameQuestion(name: String, onClose: () -> Unit, onRename: (String) -> Unit) {
    val theme = LocalAppTheme.current
    val focus = remember { FocusRequester() }
    var typed by remember { mutableStateOf(TextFieldValue(name, TextRange(name.length))) }
    fun save() {
        onClose()
        onRename(typed.text)
    }
    AlertDialog(
        onClose, containerColor = theme.cardBackgroundColor,
        title = { Text(tr("Rename"), color = theme.primaryTextColor, style = Type.headline) },
        text = {
            OutlinedTextField(typed, { typed = it }, Modifier.fillMaxWidth().focusRequester(focus).testTag("rename.name"), label = { Text(tr("Name")) }, singleLine = true,
                keyboardOptions = KeyboardOptions(KeyboardCapitalization.Words, imeAction = ImeAction.Done), keyboardActions = KeyboardActions { save() })
            LaunchedEffect(Unit) { focus.requestFocus() }
        },
        confirmButton = { TextButton(::save) { Text(tr("Save"), color = theme.accentColor, style = Type.subheadline) } },
        dismissButton = { TextButton(onClose) { Text(tr("Cancel"), color = theme.accentColor, style = Type.subheadline) } },
    )
}

/** A bani that played in this voice still does, under the number the new name gave it. */
private fun rename(app: AmritBaniApp, r: FamilyVoices.Recording, name: String) {
    app.family.rename(r.track, name)
    val voice = app.family.recording(r.track)?.voiceId ?: return
    if (r.shabad == null && voice != r.voiceId && app.settings.voice(r.bani) == r.voiceId) app.settings.choose(voice, r.bani.toString())
}

/** Sends the recording itself, through whatever app is chosen, under a name that reads well: "Mataji, Japji Sahib.m4a". */
private suspend fun share(context: Context, app: AmritBaniApp, r: FamilyVoices.Recording) {
    val file: File = app.family.file(r.track) ?: return
    val title = withContext(Dispatchers.IO) { app.recordings.title(r) }.filterNot { it in "|।॥\u2060" }.trim()
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file, FamilyVoices.safe("${r.name}, $title") + ".m4a")
    val send = Intent(Intent.ACTION_SEND).setType("audio/mp4").putExtra(Intent.EXTRA_STREAM, uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    send.clipData = ClipData.newRawUri(null, uri)
    context.startActivity(Intent.createChooser(send, null))
}
