package com.omspark.amritbani.ui.recordings

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.keepScreenOn
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.omspark.amritbani.speech.FamilyRecorder
import com.omspark.amritbani.speech.FamilyRecorder.Phase
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.MainButton
import com.omspark.amritbani.ui.MicrophoneRefused
import com.omspark.amritbani.ui.SideButton
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.reader.clock
import com.omspark.amritbani.ui.tr

/**
 * Under the words being sung or recited: what to do, the clock, and Start, Pause, Resume and Finish. The screen stays on
 * while it records. [refused]: the microphone isn't allowed. [onChoose]: a recording made earlier can be taken instead.
 */
@Composable
fun RecorderBar(recorder: FamilyRecorder, refused: Boolean, hint: String?, onStart: () -> Unit, onFinish: () -> Unit, onChoose: (() -> Unit)? = null) {
    val theme = LocalAppTheme.current
    // One that can't go on, on a full phone perhaps, ends there: what was recorded is saved, or said to be unsaved.
    LaunchedEffect(recorder.canResume) { if (recorder.isGoing && !recorder.canResume) onFinish() }
    Column(
        (if (recorder.isGoing) Modifier.keepScreenOn() else Modifier).fillMaxWidth().background(theme.cardBackgroundColor).padding(horizontal = 20.dp, vertical = 14.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterHorizontally,
    ) {
        if (refused) return@Column MicrophoneRefused()
        val text = if (recorder.phase == Phase.FAILED) tr("This couldn't start. Try again.") else hint
        if (text != null) Text(text, color = theme.primaryTextColor, style = Type.body, textAlign = TextAlign.Center)
        Text(tr("Keep AmritBani open while you record. Leaving it or locking the %@ pauses the recording.", deviceName()),
            color = theme.secondaryTextColor, style = Type.footnote, textAlign = TextAlign.Center)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(16.dp, Alignment.CenterHorizontally), verticalArrangement = Arrangement.spacedBy(8.dp),
            itemVerticalAlignment = Alignment.CenterVertically) {
            if (recorder.isGoing) Clock(recorder)
            when (recorder.phase) {
                Phase.RECORDING -> {
                    SideButton(tr("Pause"), onClick = recorder::pause)
                    MainButton(tr("Finish"), onClick = onFinish)
                }
                Phase.PAUSED -> {
                    MainButton(tr("Resume"), enabled = recorder.canResume && !recorder.isResuming, onClick = recorder::resume)
                    SideButton(tr("Finish"), onClick = onFinish)
                }
                else -> {
                    MainButton(tr("Start"), onClick = onStart)
                    if (onChoose != null) SideButton(tr("Choose a recording"), onClick = onChoose)
                }
            }
        }
    }
}

/** Paused, it goes quiet, so it's plain the recording waits for Resume. Resuming, it turns until the microphone is back. */
@Composable
private fun Clock(recorder: FamilyRecorder) {
    val theme = LocalAppTheme.current
    val recording = recorder.phase == Phase.RECORDING
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        if (recorder.isResuming) CircularProgressIndicator(Modifier.size(16.dp), color = theme.accentColor, strokeWidth = 2.dp)
        else RecordDot(if (recording) RecordRed else theme.secondaryTextColor)
        Text(clock(recorder.elapsed), Modifier.testTag("record.clock"), color = if (recording) theme.primaryTextColor else theme.secondaryTextColor,
            style = Type.title.copy(fontFeatureSettings = "tnum"))
    }
}
