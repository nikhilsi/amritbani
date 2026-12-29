package com.omspark.amritbani.ui.reader

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Error
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material.icons.outlined.RadioButtonUnchecked
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.IconButtonDefaults
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.keepScreenOn
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleStartEffect
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.withResumed
import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.data.TimingEntry
import com.omspark.amritbani.logic.ReaderItem
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.speech.LearnLesson
import com.omspark.amritbani.speech.LearnLesson.Phase
import com.omspark.amritbani.speech.LearnProgress
import com.omspark.amritbani.speech.LearnScorer
import com.omspark.amritbani.speech.LearnScorer.Mark
import com.omspark.amritbani.speech.LearnScorer.Tip
import com.omspark.amritbani.speech.LessonLine
import com.omspark.amritbani.speech.LessonLines
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.FullSheet
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.MainButton
import com.omspark.amritbani.ui.MicrophoneRefused
import com.omspark.amritbani.ui.ModelDownload
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.SideButton
import com.omspark.amritbani.ui.Spinner
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.rememberMicrophonePermission
import com.omspark.amritbani.ui.tr
import java.io.File
import kotlinx.coroutines.delay

/** Learn on a bani: the lines a lesson can teach in the chosen voice, and the lesson open over the page, if one is. */
class LessonHost(val label: String, private val lines: List<LessonLine>, private val startIndex: () -> Int, private val open: (Int) -> Unit) {
    /** Learn from here is offered on a line a lesson has, or one with such a line after it. */
    fun canStart(item: ReaderItem): Boolean = (item.baniRow ?: 0) <= lines.last().row

    /** Opens a lesson at a line's row, or where the last lesson reached. */
    fun open(row: Int?) {
        val at = if (row == null) startIndex() else lines.indexOfFirst { it.row >= row }
        if (at >= 0) open.invoke(at)
    }
}

/** Learn for a bani, and its screen when it's open. Null where there's no lesson, or the phone can't run the model. */
@Composable
fun rememberLesson(bani: Int, name: String, items: List<ReaderItem>, recording: AudioTrack?, timing: List<TimingEntry>?): LessonHost? {
    val app = LocalApp.current
    var openAt by remember { mutableStateOf<Int?>(null) }
    val lines by loaded(items, timing) {
        if (!app.hasSpeech || recording?.isTimed != true || timing == null) null
        else LessonLines.make(items.map { item ->
            val words = ReaderLogic.splitWords(item.line.g)
            LessonLines.Shown(item.baniRow, item.line, ReaderLogic.spokenWordIndices(words, ReaderLogic.Script.GURMUKHI).map { words[it] })
        }, timing).takeIf { it.isNotEmpty() }
    }
    val ready = lines
    if (ready == null || recording == null) return null
    val rows = ready.map { it.row }
    val label = tr(when (app.learnProgress.status(bani, rows)) {
        LearnProgress.Status.NEW -> "Learn"
        LearnProgress.Status.LEARNING -> "Learning"
        LearnProgress.Status.LEARNED -> "Learned"
    })
    openAt?.let { at -> LessonScreen(bani, name, remember { ready }, at, remember { recording }) { openAt = null } }
    return LessonHost(label, ready, { app.learnProgress.startIndex(bani, rows) }) { openAt = it }
}

/** The lesson, line by line: hear the voice, recite, see each word's mark and one tip, then once from memory. */
@Composable
private fun LessonScreen(bani: Int, name: String, lines: List<LessonLine>, startIndex: Int, track: AudioTrack, onClose: () -> Unit) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val microphone = rememberMicrophonePermission()
    var lesson by remember { mutableStateOf<LearnLesson?>(null) }
    /** While the voice's recording downloads: the share done. */
    var share by remember { mutableStateOf<Float?>(null) }
    var waitingForWiFi by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    val ready = app.model.state == KirtanModelStore.State.Ready

    /** The voice's recording on the phone, downloaded first when it isn't there yet. */
    suspend fun recording(): File? {
        if (FamilyVoices.isFamily(track.track)) return app.family.file(track.track)
        val downloads = app.downloads
        downloads.localFile(track)?.let { return it }
        downloads.fetchNow(track, app.data.audio.baseUrl)
        try {
            while (true) {
                share = downloads.share(track)
                waitingForWiFi = track.track in downloads.queued && !downloads.isFetching(track) && !downloads.onWiFi
                delay(400)
                downloads.localFile(track)?.let { return it }
                if (track.track in downloads.queued) downloads.watch() else if (!downloads.isFetching(track)) return null
            }
        } finally {
            share = null
        }
    }

    LaunchedEffect(ready, microphone.refused) {
        if (!ready || lesson != null || microphone.refused) return@LaunchedEffect
        val file = recording()
        if (file == null) failed = true
        // Android answers no by itself when the app isn't in front, so the question waits for it.
        else lifecycle.withResumed { microphone.ask { lesson = LearnLesson(app, bani, lines, startIndex, file).also { it.open() } } }
    }
    DisposableEffect(Unit) {
        val holder = Any()
        app.playback.hold(true, holder)
        onDispose {
            lesson?.close()
            app.playback.hold(false, holder)
        }
    }
    LifecycleStartEffect(lesson) {
        lesson?.cameBack()
        onStopOrDispose { if (lifecycle.currentState < Lifecycle.State.STARTED) lesson?.left() }
    }

    FullSheet(name, onClose) {
        Box(Modifier.fillMaxSize().keepScreenOn().verticalScroll(rememberScrollState()), contentAlignment = Alignment.TopCenter) {
            Column(Modifier.widthIn(max = 640.dp).fillMaxWidth().padding(20.dp), Arrangement.spacedBy(18.dp)) {
                val now = lesson
                if (!ready) ModelDownload("Learn needs a one-time download of 128 MB, the same one Find by listening uses. The download uses Wi-Fi.")
                else if (microphone.refused) MicrophoneRefused()
                else if (failed || now?.phase == Phase.FAILED) Text(tr("This couldn't start. Try again."), color = theme.primaryTextColor, style = Type.body)
                else if (now == null) share.let { done ->
                    if (done == null) return@let Spinner()
                    LinearProgressIndicator({ done }, Modifier.fillMaxWidth(), color = theme.accentColor, trackColor = theme.secondaryTextColor.copy(alpha = 0.2f))
                    Text(if (waitingForWiFi) tr("Waiting for Wi-Fi") else tr("Downloading, %lld%%", (done * 100).toInt()), color = theme.secondaryTextColor, style = Type.subheadline)
                }
                else if (now.phase == Phase.FINISHED) {
                    Text(tr("That's the end of %@.", name), color = theme.primaryTextColor, style = Type.body)
                    MainButton(tr("Close"), onClick = onClose)
                } else now.current?.let { LinePage(now, it) }
            }
        }
    }
}

@Composable
private fun LinePage(lesson: LearnLesson, line: LessonLine) {
    val theme = LocalAppTheme.current
    Text("${lesson.index + 1} / ${lesson.lines.size}", Modifier.clearAndSetSemantics {}, color = theme.secondaryTextColor, style = Type.caption)
    // From memory, only the first letters show until the take is marked.
    val hide = lesson.memory && lesson.phase != Phase.SCORED
    Text(if (hide) LearnScorer.firstLetters(line.line.g) else ReaderLogic.displayGurmukhi(line.line.g), Modifier.testTag("learn.line"),
        color = theme.primaryTextColor, fontFamily = SantLipi, fontSize = 28.sp, lineHeight = 49.sp)
    if (!hide) MarkedWords(line, lesson.score?.marks)
    Text(guidance(lesson, line), Modifier.fillMaxWidth().semantics { liveRegion = LiveRegionMode.Polite }.testTag("learn.tip"), color = theme.primaryTextColor, style = Type.body)
    MicrophoneButton(lesson)
    val scored = lesson.phase == Phase.SCORED
    val busy = lesson.phase == Phase.RECORDING || lesson.phase == Phase.SCORING || lesson.phase == Phase.PREPARING
    FlowRow(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        SideButton(tr("Hear again"), enabled = lesson.phase == Phase.READY || scored, onClick = lesson::hear)
        if (scored) {
            SideButton(tr("Try again"), onClick = lesson::tryAgain)
            if (!lesson.memory) SideButton(tr("From memory"), onClick = lesson::fromMemory)
        }
        if (lesson.score?.tip == Tip.AllRight) MainButton(tr("Next line"), enabled = !busy, onClick = lesson::next)
        else SideButton(tr("Next line"), enabled = !busy, onClick = lesson::next)
    }
}

/** The Roman words, each with its mark after a take: a symbol as well as a color. */
@Composable
private fun MarkedWords(line: LessonLine, marks: List<Mark>?) {
    val theme = LocalAppTheme.current
    val settings = LocalApp.current.settings
    FlowRow(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        line.words.forEachIndexed { k, word ->
            val mark = marks?.getOrNull(k)
            val color = when (mark) {
                Mark.Right -> theme.accentColor
                Mark.Slipped, Mark.Skipped -> theme.slippedColor
                else -> theme.secondaryTextColor
            }
            val name = when (mark) {
                Mark.Right -> tr("Right")
                Mark.Slipped, Mark.Skipped -> tr("Slipped")
                Mark.NotChecked -> tr("Not checked")
                null -> ""
            }
            Row(Modifier.clearAndSetSemantics { contentDescription = word; if (name.isNotEmpty()) stateDescription = name }, Arrangement.spacedBy(4.dp), Alignment.CenterVertically) {
                if (mark != null) Icon(when (mark) {
                    Mark.Right -> Icons.Filled.CheckCircle
                    Mark.NotChecked -> Icons.Outlined.RadioButtonUnchecked
                    else -> Icons.Filled.Error
                }, null, Modifier.size(18.dp), tint = color)
                Text(word, color = color, style = Type.body, fontWeight = if (marks != null) FontWeight.Medium else FontWeight.Normal)
            }
        }
    }
    if (marks == null) return
    Text(tr("%lld of %lld words checked", marks.count { it != Mark.NotChecked }, marks.size), color = theme.secondaryTextColor, style = Type.caption)
    if (Mark.NotChecked in marks && !settings.hasSeenNotChecked) {
        Text(tr("Not checked: AmritBani can't hear this word reliably yet."), color = theme.secondaryTextColor, style = Type.caption)
        DisposableEffect(Unit) { onDispose { settings.hasSeenNotChecked = true } }
    }
}

/** What to do now, or the try's one tip. */
@Composable
private fun guidance(lesson: LearnLesson, line: LessonLine): String = when {
    lesson.phase == Phase.RECORDING -> tr("Listening. Tap again when you finish.")
    lesson.startError -> tr("This couldn't start. Try again.")
    lesson.phase == Phase.SCORED -> when (val tip = lesson.score!!.tip) {
        is Tip.Skipped -> tr("You skipped %@.", line.name(tip.word))
        is Tip.Slipped -> tr("Listen again to %@.", line.name(tip.word))
        Tip.EndedEarly -> tr("That take didn't finish. Try the whole line.")
        Tip.NothingHeard -> tr("AmritBani didn't hear that. Try again, a little closer to your %@.", deviceName())
        Tip.CantCheck -> tr("Not checked: AmritBani can't hear this word reliably yet.")
        Tip.AllRight -> tr(if (lesson.learnedNow) "Learned. Next line when you're ready." else "All words right. Next line when you're ready.")
    }
    lesson.memory -> tr("Now from memory. Only the first letters show.")
    else -> tr("Listen, then tap the microphone and recite the line.")
}

@Composable
private fun MicrophoneButton(lesson: LearnLesson) {
    val theme = LocalAppTheme.current
    val recording = lesson.phase == Phase.RECORDING
    val enabled = lesson.phase != Phase.PREPARING && lesson.phase != Phase.SCORING
    val label = tr(if (recording) "Listening. Tap again when you finish." else if (lesson.memory) "Now from memory. Only the first letters show."
        else "Listen, then tap the microphone and recite the line.")
    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
        IconButton(lesson::toggleTake, Modifier.size(76.dp).testTag("learn.microphone"), enabled,
            IconButtonDefaults.iconButtonColors(theme.accentColor, theme.onAccentColor, theme.accentColor.copy(alpha = 0.5f), theme.onAccentColor)) {
            Icon(if (recording) Icons.Filled.Stop else Icons.Filled.Mic, label, Modifier.size(34.dp))
        }
    }
}
