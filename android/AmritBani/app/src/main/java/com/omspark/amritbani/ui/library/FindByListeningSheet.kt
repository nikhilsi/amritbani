package com.omspark.amritbani.ui.library

import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.keepScreenOn
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.logic.ReaderLogic
import com.omspark.amritbani.speech.KirtanListener
import com.omspark.amritbani.speech.KirtanListener.Phase
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.speech.KirtanSearch
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.FullSheet
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.LocalNavigator
import com.omspark.amritbani.ui.MainButton
import com.omspark.amritbani.ui.MicrophoneRefused
import com.omspark.amritbani.ui.ModelDownload
import com.omspark.amritbani.ui.Route
import com.omspark.amritbani.ui.SantLipi
import com.omspark.amritbani.ui.Spinner
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.WhenLeft
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.recordings.Kirtan
import com.omspark.amritbani.ui.recordings.RecordDot
import com.omspark.amritbani.ui.recordings.RecordRed
import com.omspark.amritbani.ui.recordings.RecordShabadSheet
import com.omspark.amritbani.ui.rememberMicrophonePermission
import com.omspark.amritbani.ui.tr

/**
 * Find by listening, as iOS's FindByListeningView: hears kirtan playing nearby and offers the three most likely
 * shabads. The listener taps one to open it, or Record to record it (#804). The first time, the kirtan model downloads.
 */
@Composable
fun FindByListeningSheet(onClose: () -> Unit) {
    val app = LocalApp.current
    val navigator = LocalNavigator.current
    val listener = remember { KirtanListener(app) }
    val microphone = rememberMicrophonePermission()
    /** This showing of the sheet has started its listen: it starts one by itself, once. */
    var started by remember { mutableStateOf(false) }
    /** Record was tapped on a result: its line, and the microphone as it is. The sheet goes on as the recording's. */
    var recording by remember { mutableStateOf<Pair<Int, Kirtan>?>(null) }
    val ready = app.model.state == KirtanModelStore.State.Ready

    // Also once the microphone is allowed in Android's Settings, after a no here.
    LaunchedEffect(ready, microphone.refused) {
        if (ready && !microphone.refused && !started) microphone.ask { started = true; listener.start() }
    }
    DisposableEffect(Unit) { onDispose { listener.stop() } }
    // Leaving the app ends the listen, so the microphone never stays on behind the listener's back. During the download
    // it closes the sheet, so a download that finishes meanwhile doesn't turn the microphone on later.
    WhenLeft { if (ready) listener.stop() else onClose() }

    recording?.let { (line, kirtan) ->
        return RecordShabadSheet(line, kirtan, onSaved = { navigator.open(Route.Recording(it, play = false)) }, onClose = onClose)
    }
    FullSheet(tr("Find by listening"), onClose) {
        Box(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), contentAlignment = Alignment.TopCenter) {
            Column(Modifier.widthIn(max = 600.dp).fillMaxWidth().padding(20.dp), Arrangement.spacedBy(20.dp)) {
                if (!ready) {
                    ModelDownload("This needs a one-time download of 128 MB. It finds the shabad from kirtan playing near you. The download uses Wi-Fi.", onNotNow = onClose)
                } else if (microphone.refused) {
                    MicrophoneRefused()
                } else {
                    Listening(listener, onAgain = { microphone.ask(listener::start) }, onRecord = { if (recording == null) recording = it to Kirtan(listener.handOver()) }) { line ->
                        listener.stop()
                        onClose()
                        app.data.index.locate(line)?.let { navigator.open(Route.Page(it.source, it.page, line)) }
                    }
                }
            }
        }
    }
}

@Composable
private fun Listening(listener: KirtanListener, onAgain: () -> Unit, onRecord: (Int) -> Unit, onOpen: (Int) -> Unit) {
    val theme = LocalAppTheme.current
    val device = deviceName()
    when (listener.phase) {
        Phase.IDLE, Phase.PREPARING -> return Spinner()
        Phase.FAILED -> {
            Text(tr("This couldn't start. Try again."), color = theme.primaryTextColor, style = Type.body)
            return MainButton(tr("Try again"), onClick = onAgain)
        }
        else -> {}
    }
    val listening = listener.phase == Phase.LISTENING
    if (listening) Row(Modifier.keepScreenOn(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        Icon(Icons.Filled.GraphicEq, null, tint = theme.accentColor)
        Text(tr("Listening. Hold your %@ near the kirtan.", device), color = theme.primaryTextColor, style = Type.body)
    }
    if (listener.results.isNotEmpty()) {
        Text(tr("Tap the shabad being sung"), color = theme.primaryTextColor, style = Type.headline)
        Column(Modifier.animateContentSize(), Arrangement.spacedBy(10.dp)) {
            for (result in listener.results) Found(result, listener.likely?.shabad == result.shabad, { onRecord(result.lineId) }) { onOpen(result.lineId) }
        }
    }
    if (listening) MainButton(tr("Stop"), onClick = listener::stop)
    else {
        // Only when nothing stood out in the whole listen, and only after a look was taken.
        if (!listener.wasLikely && listener.looked) {
            Text(tr("No shabad stood out. Try holding your %@ closer to the sound, then listen again.", device), color = theme.secondaryTextColor, style = Type.body)
        }
        MainButton(tr("Try again"), onClick = onAgain)
    }
}

/** A result: tapping it opens its page, and Record starts recording it. */
@Composable
private fun Found(result: KirtanSearch.Result, likely: Boolean, onRecord: () -> Unit, onOpen: () -> Unit) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val line by loaded(result.lineId) { app.data.line(result.lineId) }
    val shape = RoundedCornerShape(10.dp)
    Column(
        Modifier.fillMaxWidth().clip(shape).background(theme.cardBackgroundColor)
            .border(BorderStroke(2.dp, if (likely) theme.accentColor else Color.Transparent), shape)
            .clickable(role = Role.Button, onClick = onOpen).padding(12.dp).testTag(if (likely) "listen.result.likely" else "listen.result"),
        Arrangement.spacedBy(4.dp),
    ) {
        if (likely) Text(tr("Likely"), Modifier.clip(CircleShape).background(theme.accentColor).padding(horizontal = 8.dp, vertical = 2.dp),
            color = theme.onAccentColor, style = Type.caption, fontWeight = FontWeight.SemiBold)
        line?.let {
            Text(ReaderLogic.displayGurmukhi(it.g), color = theme.primaryTextColor, fontFamily = SantLipi, fontSize = 20.sp, lineHeight = 34.sp)
            app.recordings.lettersUnder(it)?.let { under -> Text(under, color = theme.secondaryTextColor, style = Type.footnote) }
        }
        FlowRow(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, itemVerticalAlignment = Alignment.CenterVertically) {
            Text(app.recordings.pageTitle(result.lineId) ?: "", color = theme.secondaryTextColor, style = Type.caption)
            val record = tr("Record")
            val spoken = listOfNotNull(record, line?.r).joinToString(". ")
            OutlinedButton(onRecord, Modifier.testTag(if (likely) "listen.record.likely" else "listen.record").semantics { contentDescription = spoken },
                border = BorderStroke(1.5.dp, RecordRed), contentPadding = PaddingValues(horizontal = 14.dp)) {
                RecordDot()
                Text(record, Modifier.padding(start = 7.dp).clearAndSetSemantics {}, color = theme.primaryTextColor, style = Type.subheadline, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}
