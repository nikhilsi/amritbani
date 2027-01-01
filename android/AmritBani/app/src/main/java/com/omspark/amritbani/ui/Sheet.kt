package com.omspark.amritbani.ui

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.speech.Microphone
import com.omspark.amritbani.theme.LocalAppTheme
import kotlinx.coroutines.delay

/** A whole screen over the one it was opened from, with its title and Close. The screen under it stays as it is. */
@Composable
fun FullSheet(title: String, onClose: () -> Unit, content: @Composable () -> Unit) {
    val theme = LocalAppTheme.current
    Dialog(onClose, DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false, dismissOnClickOutside = false)) {
        val window = (LocalView.current.parent as DialogWindowProvider).window
        SideEffect {
            window.setDimAmount(0f)
            WindowCompat.getInsetsController(window, window.decorView).run {
                isAppearanceLightStatusBars = !theme.isDark
                isAppearanceLightNavigationBars = !theme.isDark
            }
        }
        Column(Modifier.fillMaxSize().background(theme.backgroundColor).safeDrawingPadding()) {
            Row(Modifier.fillMaxWidth().heightIn(min = 56.dp).padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                Spacer(Modifier.width(48.dp))
                Text(title, Modifier.weight(1f).semantics { heading() }, color = theme.primaryTextColor, style = Type.headline, textAlign = TextAlign.Center)
                BarButton(Icons.Filled.Close, tr("Close"), onClose)
            }
            content()
        }
    }
}

/** The button for what most people do next. */
@Composable
fun MainButton(text: String, modifier: Modifier = Modifier, enabled: Boolean = true, onClick: () -> Unit) {
    val theme = LocalAppTheme.current
    Button(onClick, modifier.heightIn(min = 48.dp), enabled, colors = ButtonDefaults.buttonColors(theme.accentColor, theme.onAccentColor)) { Text(text, style = Type.subheadline) }
}

/** Another button beside it. */
@Composable
fun SideButton(text: String, modifier: Modifier = Modifier, enabled: Boolean = true, onClick: () -> Unit) {
    val theme = LocalAppTheme.current
    OutlinedButton(onClick, modifier.heightIn(min = 48.dp), enabled, colors = ButtonDefaults.outlinedButtonColors(contentColor = theme.primaryTextColor),
        border = BorderStroke(1.dp, theme.secondaryTextColor.copy(alpha = 0.4f))) { Text(text, style = Type.subheadline) }
}

/** A question, or something to know, over the screen. */
@Composable
fun Ask(title: String, text: String? = null, confirm: String, onConfirm: () -> Unit, cancel: String? = null, onClose: () -> Unit) {
    val theme = LocalAppTheme.current
    AlertDialog(
        onClose, containerColor = theme.cardBackgroundColor, titleContentColor = theme.primaryTextColor, textContentColor = theme.primaryTextColor,
        title = { Text(title, style = Type.headline) }, text = text?.let { { Text(it, style = Type.subheadline) } },
        confirmButton = { TextButton({ onClose(); onConfirm() }) { Text(confirm, color = theme.accentColor) } },
        dismissButton = cancel?.let { { TextButton(onClose) { Text(it, color = theme.primaryTextColor) } } },
    )
}

/** The microphone's permission: asked for when it's first needed. */
class MicrophonePermission(private val allowed: () -> Boolean, private val request: () -> Unit) {
    var refused by mutableStateOf(false)
    private var then: (() -> Unit)? = null

    fun ask(then: () -> Unit) {
        if (allowed()) {
            refused = false
            return then()
        }
        this.then = then
        request()
    }

    fun answered(yes: Boolean) {
        refused = !yes
        if (yes) then?.invoke()
        then = null
    }

    /** Back from Android's Settings: it may be allowed now. */
    fun checkAgain() { if (refused && allowed()) refused = false }
}

@Composable
fun rememberMicrophonePermission(): MicrophonePermission {
    val context = LocalContext.current
    lateinit var permission: MicrophonePermission
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { permission.answered(it) }
    permission = remember { MicrophonePermission({ Microphone.allowed(context) }) { launcher.launch(android.Manifest.permission.RECORD_AUDIO) } }
    LifecycleResumeEffect(Unit) {
        permission.checkAgain()
        onPauseOrDispose {}
    }
    return permission
}

/** What to say when the microphone was refused, with the way to allow it. */
@Composable
fun MicrophoneRefused() {
    val context = LocalContext.current
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text(tr("AmritBani needs the microphone to listen. Tap Open Settings, then Permissions, and allow the microphone."),
            color = LocalAppTheme.current.primaryTextColor, style = Type.body)
        MainButton(tr("Open Settings")) {
            context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
        }
    }
}

/** The speech model's size as the texts give it. */
@Composable
fun modelSize(): String = android.text.format.Formatter.formatShortFileSize(LocalContext.current, KirtanModelStore.FILE.bytes)

/**
 * The speech model's one-time download, asked for where it's first needed. [text] says what for; the iPhone's texts
 * name its own model's size, 128 MB, which becomes this one's.
 */
@Composable
fun ModelDownload(text: String, onNotNow: (() -> Unit)? = null) {
    val app = LocalApp.current
    val theme = LocalAppTheme.current
    val state = app.model.state
    val device = deviceName()
    var shortOfSpace by remember { mutableStateOf<String?>(null) }
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(16.dp)) {
        Text(tr(text).replace("128 MB", modelSize()), color = theme.primaryTextColor, style = Type.body)
        if (state is KirtanModelStore.State.Downloading) {
            WatchDownloads()
            LinearProgressIndicator({ state.share }, Modifier.fillMaxWidth(), color = theme.accentColor, trackColor = theme.secondaryTextColor.copy(alpha = 0.2f))
            Text(if (state.waitingForWiFi) tr("Waiting for Wi-Fi") else tr("Downloading, %lld%%", (state.share * 100).toInt()),
                color = theme.secondaryTextColor, style = Type.subheadline)
        } else {
            if (state == KirtanModelStore.State.Failed) Text(tr("This couldn't start. Try again."), color = theme.secondaryTextColor, style = Type.subheadline)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                MainButton(tr("Download")) {
                    shortOfSpace = app.model.shortOfSpace(device)
                    if (shortOfSpace == null) app.model.download()
                }
                if (onNotNow != null) SideButton(tr("Not now"), onClick = onNotNow)
            }
        }
    }
    shortOfSpace?.let { Ask(tr("Not enough space"), it, tr("OK"), {}) { shortOfSpace = null } }
}

/** While this is on screen and the app is in front, looks twice a second at what the downloads have brought. */
@Composable
fun WatchDownloads() {
    val downloads = LocalApp.current.downloads
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(lifecycle) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            while (true) {
                downloads.watch()
                delay(500)
            }
        }
    }
}

/**
 * Calls [action] when the app is left: another app in front, or the phone locked. At once, on the way out: a coroutine of
 * the screen's, used before, ran only when the app came back, and the microphone stayed on until then (found on a Pixel
 * 8a, Dec 31).
 */
@Composable
fun WhenLeft(action: () -> Unit) {
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val latest by rememberUpdatedState(action)
    DisposableEffect(lifecycle) {
        val observer = LifecycleEventObserver { _, event -> if (event == Lifecycle.Event.ON_STOP) latest() }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer) }
    }
}
