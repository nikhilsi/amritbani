package com.omspark.amritbani.ui.reader

import android.net.Uri
import android.util.Log
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.keepScreenOn
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.logic.ReaderItem
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.speech.AudioFiles
import com.omspark.amritbani.speech.FamilyRecorder
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.Ask
import com.omspark.amritbani.ui.FullSheet
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.MainButton
import com.omspark.amritbani.ui.MicrophoneRefused
import com.omspark.amritbani.ui.ModelDownload
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.SideButton
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.WhenLeft
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.rememberMicrophonePermission
import com.omspark.amritbani.ui.tr
import java.io.File
import java.io.IOException
import java.util.UUID
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private sealed interface Step {
    data object Who : Step
    data object Recording : Step
    /** A chosen recording being brought in. */
    data object BringingIn : Step
    /** The saved recording waits for the model to download. */
    data object NeedsModel : Step
    data object Timing : Step
    data class Ready(val voice: Int, val lit: Int, val total: Int) : Step
    /** [retry]: the recording is kept, and saving or timing it can be tried again. */
    data class Failed(val message: String, val retry: Boolean) : Step
}

private enum class Source { RECORD, CHOOSE }

/**
 * Add a family member's recitation of a bani as a voice, as iOS's AddFamilyVoiceView: who is reciting, then record with
 * the bani's text on screen or choose a recording, then the phone works out when each line starts, then the new voice
 * plays. A finished or chosen recording is saved at once, before its timing, so closing the screen after that keeps it.
 * Only a recording still in progress can be thrown away, and the screen asks first. If this screen goes any other way,
 * what was recorded is saved.
 */
@Composable
fun AddFamilyVoiceSheet(bani: Int, baniName: String, items: List<ReaderItem>, onClose: () -> Unit) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val recorder = remember { FamilyRecorder(app) }
    val microphone = rememberMicrophonePermission()
    var step by remember { mutableStateOf<Step>(Step.Who) }
    var name by rememberSaveable { mutableStateOf("") }
    var replacing by remember { mutableStateOf<Source?>(null) }
    var askDelete by remember { mutableStateOf(false) }
    /** The saved recording waiting to be timed. */
    var pending by remember { mutableStateOf<Int?>(null) }
    var share by remember { mutableFloatStateOf(0f) }
    var starting by remember { mutableStateOf(false) }
    val typed = name.trim()
    val modelReady = app.model.state == KirtanModelStore.State.Ready
    val couldntStart = tr("This couldn't start. Try again.")
    val cantOpen = tr("AmritBani can't open this recording. Try another one.")

    fun startTiming() {
        val track = pending ?: return
        if (app.model.state != KirtanModelStore.State.Ready) {
            step = Step.NeedsModel
            return
        }
        step = Step.Timing
        scope.launch {
            step = try {
                // Without the bani's lines the count is over every row, not over none.
                val shown = items.mapNotNull { it.baniRow }.toSet().ifEmpty { null }
                app.familyTiming.time(track, shown).let { Step.Ready(it.voiceId, it.lit, it.total) }
            } catch (e: CancellationException) {
                throw e                     // the screen closed: the recording stays, to be timed at the next launch
            } catch (e: Exception) {
                Log.w("AmritBani", "The timing failed", e)
                Step.Failed(couldntStart, retry = true)
            }
        }
    }

    val title = app.data.baniSummary(bani)?.englishName ?: baniName

    /** The recording a new one replaces stops first if it's playing or queued. */
    fun stopTheOldOne() {
        val old = app.family.existingVoice(typed)?.let { app.family.recording(it.id, bani) } ?: return
        if (app.playback.items.any { it.track.track == old.track }) app.playback.stop()
    }

    fun startRecording() {
        if (recorder.isGoing || starting) return                // a second tap before the button changed
        starting = true
        scope.launch {
            try {
                recorder.start(app.family.begin(typed, bani, title))
            } catch (e: IOException) {
                Log.w("AmritBani", "No room to record", e)
                step = Step.Failed(couldntStart, retry = false)
            } finally {
                starting = false
            }
        }
    }

    /** The finished recording, saved at once as this voice's recording of the bani, then timed. */
    fun saveRecording() {
        step = Step.BringingIn
        stopTheOldOne()
        // Not this screen's own work: closing it now doesn't stop the saving.
        val saved = app.scope.async { runCatching { app.family.saveUnfinished(replace = true) } }
        scope.launch {
            val result = saved.await()
            pending = result.getOrNull()?.track
            if (pending != null) return@launch startTiming()
            Log.w("AmritBani", "The recording couldn't be saved", result.exceptionOrNull())
            step = Step.Failed(couldntStart, retry = result.isFailure)
        }
    }


    /** A chosen recording: brought in as AAC off the main thread, then saved. The file it came from is untouched. */
    fun bringIn(source: Uri) {
        step = Step.BringingIn
        share = 0f
        scope.launch {
            val target = File(context.cacheDir, "chosen-${UUID.randomUUID()}.m4a")
            try {
                withContext(Dispatchers.Default) { AudioFiles.importAudio(context, source, target, { share = it.toFloat() }, { ensureActive() }) }
                stopTheOldOne()
                pending = app.family.addPending(target, typed, bani, title, AudioFiles.duration(target) ?: 0.0).track
                startTiming()
            } catch (e: CancellationException) {
                target.delete()
                throw e
            } catch (e: Exception) {
                Log.w("AmritBani", "The recording couldn't be opened", e)
                step = Step.Failed(cantOpen, retry = false)
            }
        }
    }

    val chooser = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { it?.let(::bringIn) }
    fun go(source: Source) = when (source) {
        Source.RECORD -> step = Step.Recording
        Source.CHOOSE -> chooser.launch("audio/*")
    }
    /** Asks before replacing this voice's recording of this bani. */
    fun choose(source: Source) {
        val voice = app.family.existingVoice(typed)
        if (voice != null && app.family.recording(voice.id, bani) != null) replacing = source else go(source)
    }

    LaunchedEffect(modelReady) { if (step == Step.NeedsModel && modelReady) startTiming() }      // it arrived: carry on
    DisposableEffect(Unit) {
        val holder = Any()
        app.playback.hold(true, holder)
        onDispose {
            app.playback.hold(false, holder)
            // This screen went without a word (Android remade it, or the app is closing): what was recorded is saved.
            if (recorder.isGoing) {
                recorder.finish()
                app.scope.launch { runCatching { app.family.saveUnfinished(replace = false) } }
            }
        }
    }
    WhenLeft { recorder.pause() }

    fun close() { if (recorder.isGoing) askDelete = true else onClose() }

    FullSheet(tr("Add a family voice"), ::close) {
        when (val now = step) {
            Step.Who -> Page {
                Text(tr("Record someone in your family reciting %@, or choose a recording you already have. AmritBani lights up each line as they recite it. The recording stays on this %@.", baniName, deviceName()),
                    color = theme.primaryTextColor, style = Type.body)
                Text(tr("Who is reciting?"), color = theme.primaryTextColor, style = Type.headline)
                OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth().testTag("family.name"), label = { Text(tr("Name, like Mataji")) }, singleLine = true,
                    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words))
                val voices = app.family.voices
                if (voices.isNotEmpty()) Row(Modifier.horizontalScroll(rememberScrollState()), Arrangement.spacedBy(8.dp)) {
                    for (voice in voices) FilterChip(voice.name.equals(typed, ignoreCase = true), { name = voice.name }, { Text(voice.name) },
                        colors = FilterChipDefaults.filterChipColors(labelColor = theme.accentColor, selectedContainerColor = theme.accentColor, selectedLabelColor = theme.onAccentColor))
                }
                FlowRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    MainButton(tr("Record now"), enabled = typed.isNotEmpty()) { choose(Source.RECORD) }
                    SideButton(tr("Choose a recording"), enabled = typed.isNotEmpty()) { choose(Source.CHOOSE) }
                }
            }
            Step.Recording -> Recording(recorder, items, microphone.refused, onStart = { microphone.ask(::startRecording) }) {
                if (recorder.isGoing) {
                    recorder.finish()
                    saveRecording()
                }
            }
            Step.BringingIn, Step.Timing -> Page(Modifier.keepScreenOn()) {
                Text(tr("Getting the lines ready. This takes a few minutes, longer for a long bani."), color = theme.primaryTextColor, style = Type.body)
                LinearProgressIndicator({ if (now == Step.Timing) (if (app.familyTiming.track == pending) app.familyTiming.share else 0f) else share }, Modifier.fillMaxWidth().testTag("family.progress"),
                    color = theme.accentColor, trackColor = theme.secondaryTextColor.copy(alpha = 0.2f))
            }
            Step.NeedsModel -> Page { ModelDownload("Getting the lines ready needs a one-time download of 128 MB, the same one Find by listening uses. The download uses Wi-Fi.") }
            is Step.Ready -> Page {
                // Most lines followed: how many. Fewer than half: the rest stay dark, but it all plays.
                Text(if (now.lit * 2 >= now.total) tr("Ready. %lld of %lld lines will light up as %@ recites.", now.lit, now.total, typed)
                    else tr("AmritBani could follow %lld of %lld lines. The others won't light up, but the whole recording plays.", now.lit, now.total),
                    color = theme.primaryTextColor, style = Type.body)
                MainButton(tr("Done")) {
                    app.settings.choose(now.voice, bani.toString())
                    onClose()
                }
            }
            is Step.Failed -> Page {
                Text(now.message, color = theme.primaryTextColor, style = Type.body)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    if (now.retry) MainButton(tr("Try again")) { if (pending == null) saveRecording() else startTiming() }
                    SideButton(tr("Close"), onClick = onClose)
                }
            }
        }
        replacing?.let { source ->
            Ask(tr("%@ already has a recording of %@. Replace it?", typed, baniName), confirm = tr("Replace"), onConfirm = { go(source) }, cancel = tr("Cancel")) { replacing = null }
        }
        if (askDelete) Ask(tr("Delete this recording?"), confirm = tr("Delete"), onConfirm = { recorder.finish(); app.family.discardUnfinished(); onClose() }, cancel = tr("Keep recording")) { askDelete = false }
    }
}

@Composable
private fun Page(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Box(modifier.fillMaxSize().verticalScroll(rememberScrollState()), contentAlignment = Alignment.TopCenter) {
        Column(Modifier.widthIn(max = 600.dp).fillMaxWidth().padding(20.dp), Arrangement.spacedBy(18.dp), content = content)
    }
}

/** The bani's text to read from, with Start, Pause and Finish under it. */
@Composable
private fun Recording(recorder: FamilyRecorder, items: List<ReaderItem>, refused: Boolean, onStart: () -> Unit, onFinish: () -> Unit) {
    val theme = LocalAppTheme.current
    Column(if (recorder.isGoing) Modifier.fillMaxSize().keepScreenOn() else Modifier.fillMaxSize()) {
        Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.TopCenter) {
            LazyColumn(Modifier.widthIn(max = 700.dp), contentPadding = PaddingValues(20.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                item { Text(tr("Tap Start, then recite from the text below. Tap Finish at the end."), color = theme.secondaryTextColor, style = Type.subheadline) }
                items(items, key = { it.id }) {
                    Text(ReaderLogic.displayGurmukhi(it.line.g), Modifier.fillMaxWidth().padding(top = if (it.shabadBreak) 10.dp else 0.dp),
                        color = theme.primaryTextColor, fontFamily = SantLipi, fontSize = 22.sp, lineHeight = 38.sp)
                }
            }
        }
        Column(Modifier.fillMaxWidth().background(theme.cardBackgroundColor).padding(horizontal = 20.dp, vertical = 14.dp), Arrangement.spacedBy(10.dp), Alignment.CenterHorizontally) {
            if (refused) return@Column MicrophoneRefused()
            if (recorder.phase == FamilyRecorder.Phase.FAILED) Text(tr("This couldn't start. Try again."), color = theme.primaryTextColor, style = Type.body)
            Text(tr("Keep AmritBani open while you record. Leaving it or locking the %@ pauses the recording.", deviceName()), color = theme.secondaryTextColor, style = Type.footnote, textAlign = TextAlign.Center)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(16.dp, Alignment.CenterHorizontally), itemVerticalAlignment = Alignment.CenterVertically) {
                // Paused, the clock goes quiet, so it's plain the recording waits for Resume.
                Text(clock(recorder.elapsed), Modifier.testTag("family.clock"), color = if (recorder.phase == FamilyRecorder.Phase.PAUSED) theme.secondaryTextColor else theme.primaryTextColor, style = Type.title)
                when (recorder.phase) {
                    FamilyRecorder.Phase.RECORDING -> {
                        SideButton(tr("Pause"), onClick = recorder::pause)
                        MainButton(tr("Finish"), onClick = onFinish)
                    }
                    FamilyRecorder.Phase.PAUSED -> {
                        if (recorder.canResume) MainButton(tr("Resume"), onClick = recorder::resume)
                        SideButton(tr("Finish"), onClick = onFinish)
                    }
                    else -> MainButton(tr("Start"), onClick = onStart)
                }
            }
        }
    }
}
