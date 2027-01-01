package com.omspark.amritbani.ui.recordings

import android.icu.text.DateFormat
import android.net.Uri
import android.text.format.DateFormat.is24HourFormat
import android.util.Log
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.data.Shabad
import com.omspark.amritbani.data.Strings
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.speech.AudioFiles
import com.omspark.amritbani.speech.FamilyRecorder
import com.omspark.amritbani.speech.FamilyVoices.OfShabad
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.speech.Microphone
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.Ask
import com.omspark.amritbani.ui.FullSheet
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.MainButton
import com.omspark.amritbani.ui.ModelDownload
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.Spinner
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.WhenLeft
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.reader.NameChips
import com.omspark.amritbani.ui.rememberMicrophonePermission
import com.omspark.amritbani.ui.tr
import java.io.File
import java.io.IOException
import java.util.Date
import kotlinx.coroutines.async
import kotlinx.coroutines.launch

/** Kirtan is being sung: recording begins at once. The microphone is null when the listening had ended. */
class Kirtan(val microphone: Microphone?)

private sealed interface Step {
    data object Recording : Step
    /** A chosen recording being brought in, or the one made here being saved. */
    data object BringingIn : Step
    data class Naming(val track: Int) : Step
    /** Saved and named. Its lines wait for the model to download. */
    data class NeedsModel(val track: Int) : Step
    /** A chosen file that can't be opened. */
    data object Unreadable : Step
    /** It couldn't be saved, on a full phone perhaps: it's kept, to try again. [chosen] is null for one recorded here. */
    data class Unsaved(val chosen: File?) : Step
    /** There's no file to record to. */
    data object NoFile : Step
}

/**
 * Record a shabad (#804, docs/record-shabad-spec.md), as iOS's RecordShabadView: the shabad's words, a clock, Pause and
 * Finish, then a name. With [kirtan], from Find by listening, it goes on with the microphone already on, and starts with
 * what it had heard. Without, from a page, it waits for Start, or takes a recording made earlier.
 *
 * The recording is saved the moment it's finished, under a name with the date, and its lines are timed from then on. So
 * closing the sheet at the name loses nothing. [line] is any line of the shabad. [onSaved] gets the recording once it's
 * named, after the sheet has closed.
 */
@Composable
fun RecordShabadSheet(line: Int, kirtan: Kirtan? = null, onSaved: (Int) -> Unit = {}, onClose: () -> Unit) {
    val app = LocalApp.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val recorder = remember { FamilyRecorder(app) }
    val permission = rememberMicrophonePermission()
    val shabad by loaded(line) { app.data.shabad(line) }
    var step by remember { mutableStateOf<Step>(Step.Recording) }
    var name by remember { mutableStateOf(TextFieldValue()) }
    var askDelete by remember { mutableStateOf(false) }
    var starting by remember { mutableStateOf(false) }
    val modelReady = app.model.state == KirtanModelStore.State.Ready

    /** "Kirtan, Dec 31, 2:14 PM", or "Shabad, ..." from a page, in the app's language. */
    fun givenName(): String {
        val locale = Strings.locale(app.strings.language)
        val now = Date()
        val at = listOf("MMMd", if (is24HourFormat(context)) "Hm" else "hm").joinToString(", ") { DateFormat.getInstanceForSkeleton(it, locale).format(now) }
        return if (kirtan != null) app.strings.text("Kirtan, %@", at) else app.strings.text("Shabad, %@", at)
    }
    fun of(shabad: Shabad) = OfShabad(shabad.source, shabad.number, line)

    /** Starts a recording, or goes on with a microphone that's on. */
    fun begin(microphone: Microphone? = null) {
        val shabad = shabad ?: return
        if (recorder.isGoing || starting) return                // a second tap before the button changed
        starting = true
        scope.launch {
            try {
                val file = app.family.begin(givenName(), of(shabad))
                if (microphone != null) recorder.take(microphone, file) else recorder.start(file)
                step = Step.Recording
            } catch (e: IOException) {
                Log.w("AmritBani", "No room to record", e)
                microphone?.stop()
                step = Step.NoFile
            } finally {
                starting = false
            }
        }
    }

    /** Saves the recording made here, or a chosen one, then asks for its name. */
    fun save(chosen: File?) {
        val shabad = shabad ?: return
        step = Step.BringingIn
        // Not this screen's own work: closing it now doesn't stop the saving or the timing.
        val work = app.scope.async {
            runCatching {
                if (chosen == null) app.family.saveUnfinished(replace = true)
                else app.family.addPending(chosen, of(shabad), givenName(), AudioFiles.duration(chosen) ?: 0.0)
            }.onSuccess { if (it != null) app.familyTiming.start(it.track) }
        }
        scope.launch {
            val result = work.await()
            val saved = result.getOrNull()
            if (saved != null) name = TextFieldValue(saved.name, TextRange(0, saved.name.length))
            step = when {
                saved != null -> Step.Naming(saved.track)
                result.isFailure -> Step.Unsaved(chosen)
                else -> Step.NoFile                             // nothing worth keeping was heard
            }
            result.exceptionOrNull()?.let { Log.w("AmritBani", "The recording couldn't be saved", it) }
        }
    }

    fun bringIn(source: Uri) {
        step = Step.BringingIn
        scope.launch { AudioFiles.bringIn(context, source)?.let(::save) ?: run { step = Step.Unreadable } }
    }

    fun done(track: Int) {
        onClose()
        onSaved(track)
    }

    /** Save: the name if one was typed, then the download when the lines still need it. */
    fun finishNaming(track: Int) {
        app.family.rename(track, name.text)
        if (modelReady) done(track) else step = Step.NeedsModel(track)
    }

    /** Throws away only a recording in progress, or one that couldn't be saved, after asking. A saved one keeps the name in the box. */
    fun close() {
        when (val now = step) {
            is Step.Naming -> {
                app.family.rename(now.track, name.text)
                done(now.track)
            }
            is Step.NeedsModel -> done(now.track)
            is Step.Unsaved -> askDelete = true
            else -> if (recorder.isGoing) askDelete = true else onClose()
        }
    }

    val chooser = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { it?.let(::bringIn) }
    LaunchedEffect(shabad != null) {
        if (shabad == null || kirtan == null || step != Step.Recording || recorder.isGoing) return@LaunchedEffect
        if (kirtan.microphone != null) begin(kirtan.microphone) else permission.ask(::begin)
    }
    DisposableEffect(Unit) {
        val holder = Any()
        app.playback.hold(true, holder)
        onDispose {
            app.playback.hold(false, holder)
            // This screen went without a word (Android remade it, or the app is closing): what was recorded is saved.
            if (recorder.isGoing) {
                recorder.finish()
                app.scope.launch { runCatching { app.family.saveUnfinished(replace = false)?.let { app.familyTiming.start(it.track) } } }
            } else kirtan?.microphone?.stop()
        }
    }
    WhenLeft { recorder.pause() }

    val title = when {
        step is Step.Naming -> tr("Save the recording")
        step == Step.Recording && !recorder.isGoing && kirtan == null -> tr("Record this shabad")
        else -> tr("Recording")
    }
    FullSheet(title, ::close) {
        when (val now = step) {
            Step.Recording -> Column(Modifier.fillMaxSize()) {
                Words(shabad, Modifier.weight(1f))
                RecorderBar(recorder, permission.refused,
                    hint = if (kirtan != null) tr("Hold your %@ near the kirtan.", deviceName()) else tr("Tap Start when they begin."),
                    onStart = { permission.ask(::begin) },
                    onFinish = {
                        if (recorder.isGoing) {             // a second tap before the screen changed
                            recorder.finish()
                            save(null)
                        }
                    },
                    onChoose = if (kirtan == null) ({ chooser.launch("audio/*") }) else null)
            }
            Step.BringingIn -> Spinner()
            is Step.Naming -> Naming(now.track, line, name, { name = it }) { finishNaming(now.track) }
            is Step.NeedsModel -> {
                Page { LinesDownload() }
                LaunchedEffect(modelReady) { if (modelReady) done(now.track) }
            }
            Step.Unreadable -> Message(tr("AmritBani can't open this recording. Try another one.")) { step = Step.Recording }
            is Step.Unsaved -> Message(tr("This couldn't be saved. Try again.")) { save(now.chosen) }
            Step.NoFile -> Message(tr("This couldn't start. Try again.")) {
                step = Step.Recording
                permission.ask(::begin)
            }
        }
        if (askDelete) Ask(tr("Delete this recording?"), confirm = tr("Delete"), onConfirm = {
            recorder.finish()
            val chosen = (step as? Step.Unsaved)?.chosen
            if (chosen != null) chosen.delete() else app.family.discardUnfinished()
            onClose()
        }, cancel = tr("Keep recording")) { askDelete = false }
    }
}

/** The shabad, in Gurmukhi and the reader's letters. */
@Composable
private fun Words(shabad: Shabad?, modifier: Modifier) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    Box(modifier.fillMaxWidth(), contentAlignment = Alignment.TopCenter) {
        LazyColumn(Modifier.widthIn(max = 700.dp), contentPadding = PaddingValues(20.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            items(shabad?.lines.orEmpty(), key = { it.id }) { line ->
                Column(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, Arrangement.spacedBy(3.dp)) {
                    Text(ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(line.g)), color = theme.primaryTextColor, fontFamily = SantLipi, fontSize = 22.sp, lineHeight = 38.sp)
                    app.recordings.lettersUnder(line)?.let { Text(it, color = theme.secondaryTextColor, style = Type.subheadline) }
                }
            }
        }
    }
}

/** The name is there and selected, so Save works at once and typing replaces it. Names used before are buttons. */
@Composable
private fun Naming(track: Int, line: Int, name: TextFieldValue, onName: (TextFieldValue) -> Unit, onSave: () -> Unit) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val focus = remember { FocusRequester() }
    val label = tr("Name")
    Page {
        Text(label, Modifier.clearAndSetSemantics {}, color = theme.primaryTextColor, style = Type.headline)
        OutlinedTextField(name, onName, Modifier.fillMaxWidth().focusRequester(focus).testTag("record.name").semantics { contentDescription = label },
            placeholder = { Text(tr("Name, like Mataji")) }, singleLine = true,
            keyboardOptions = KeyboardOptions(KeyboardCapitalization.Words, imeAction = ImeAction.Done), keyboardActions = KeyboardActions { onSave() })
        NameChips(app.family.voices.map { it.name }, name.text) { onName(TextFieldValue(it, TextRange(it.length))) }
        app.family.recording(track)?.let { r ->
            Text(listOfNotNull(recordingLength(r.duration), app.recordings.pageTitle(line)).joinToString(", "), color = theme.secondaryTextColor, style = Type.subheadline)
        }
        MainButton(tr("Save"), Modifier.testTag("record.save"), onClick = onSave)
    }
    LaunchedEffect(Unit) { focus.requestFocus() }
}

/** The one-time download a recording's lines need, the same one Find by listening uses. */
@Composable
fun LinesDownload() = ModelDownload("Getting the lines ready needs a one-time download of 128 MB, the same one Find by listening uses. The download uses Wi-Fi.")

@Composable
private fun Message(text: String, onAgain: () -> Unit) = Page {
    Text(text, color = LocalAppTheme.current.primaryTextColor, style = Type.body)
    MainButton(tr("Try again"), onClick = onAgain)
}

/** A page of a recording sheet, which scrolls. */
@Composable
fun Page(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Box(modifier.fillMaxSize().verticalScroll(rememberScrollState()), contentAlignment = Alignment.TopCenter) {
        Column(Modifier.widthIn(max = 600.dp).fillMaxWidth().padding(20.dp), Arrangement.spacedBy(18.dp), content = content)
    }
}
