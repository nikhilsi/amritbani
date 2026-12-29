package com.omspark.amritbani.ui.reader

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.SkipNext
import androidx.compose.material.icons.filled.SkipPrevious
import androidx.compose.material.icons.outlined.RadioButtonUnchecked
import androidx.compose.material.icons.outlined.School
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.IconButtonDefaults
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.tr
import java.util.Locale

/** A voice in the player's menu. */
data class VoiceChoice(val id: Int, val name: String)

/** What the player bar shows and does on one screen: a bani's, or a book page's. */
class PlayerBarState(
    /** This screen's recording is the one loaded in the player. */
    val isLoaded: Boolean,
    val voice: VoiceChoice,
    val voices: List<VoiceChoice>,
    val onChooseVoice: (Int) -> Unit,
    /** Says which voice plays when the chosen one doesn't recite this length. */
    val fallbackNote: String? = null,
    /** The saved line, before playback starts, when there's a place to continue from. */
    val continueLine: String? = null,
    val onPlay: () -> Unit,
    /** Play carries on with what's loaded: called before it does. */
    val onResume: () -> Unit = {},
    val startOverLabel: String,
    val onStartOver: () -> Unit,
    /** False for a recording with no line timings: Previous and Next skip 15 seconds, and Follow is hidden. */
    val timed: Boolean = true,
    val onAddFamilyVoice: (() -> Unit)? = null,
    /** Learn, with the bani's progress on its label. Null where there's no lesson. */
    val learnLabel: String? = null,
    val onLearn: () -> Unit = {},
)

/**
 * The player at the bottom of a bani or a book page: play and pause, the line before and after, the position, the
 * speed, the voice, and the Follow switch.
 */
@Composable
fun PlayerBar(state: PlayerBarState) {
    val theme = LocalAppTheme.current
    val playback = LocalApp.current.playback
    val density = LocalDensity.current
    // The player stops growing before the largest text sizes, so the page keeps room to read. The Gurbani grows on.
    CompositionLocalProvider(LocalDensity provides Density(density.density, minOf(density.fontScale, 1.6f))) {
        Column(
            Modifier.fillMaxWidth().background(theme.cardBackgroundColor)
                .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Bottom + WindowInsetsSides.Horizontal))
                .padding(horizontal = 16.dp).padding(top = 8.dp, bottom = 4.dp).testTag("player.bar"),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            val problem = playback.problem
            if (state.isLoaded && problem != null) Note(problem)
            else if (state.isLoaded && playback.stalled) Note(tr("Waiting for the internet."))
            if (state.isLoaded) Position()
            else if (state.continueLine != null) ContinueLine(state)
            Controls(state)
            if (state.isLoaded) playback.setName?.let { set ->
                Text(if (playback.isBook) set else tr("%@ · %lld of %lld", set, playback.index + 1, playback.items.size),
                    color = theme.secondaryTextColor, style = Type.caption, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            FlowRow(horizontalArrangement = Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally)) {
                VoiceButton(state)
                if (state.learnLabel != null) OutlinedButton(state.onLearn, border = BorderStroke(1.dp, theme.accentColor.copy(alpha = 0.5f))) {
                    Icon(Icons.Outlined.School, null, Modifier.size(18.dp), tint = theme.accentColor)
                    Text(state.learnLabel, Modifier.padding(start = 6.dp), color = theme.accentColor, style = Type.footnote, fontWeight = FontWeight.Medium)
                }
            }
            if (state.fallbackNote != null) {
                Text(state.fallbackNote, color = theme.secondaryTextColor, style = Type.caption, textAlign = TextAlign.Center)
            }
        }
    }
}

@Composable
private fun Note(text: String) =
    Text(text, Modifier.padding(bottom = 4.dp), color = LocalAppTheme.current.primaryTextColor, style = Type.footnote, textAlign = TextAlign.Center)

@Composable
private fun ContinueLine(state: PlayerBarState) {
    val theme = LocalAppTheme.current
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        // Three lines at most: it points to the place, which the page shows in full.
        Text(tr("Continue from: %@", state.continueLine!!), Modifier.weight(1f).testTag("player.continue"), color = theme.secondaryTextColor,
            style = Type.footnote, maxLines = 3, overflow = TextOverflow.Ellipsis)
        TextButton(state.onStartOver) { Text(state.startOverLabel, color = theme.accentColor, style = Type.footnote) }
    }
}

@Composable
private fun Controls(state: PlayerBarState) {
    val theme = LocalAppTheme.current
    val app = LocalApp.current
    val playback = app.playback
    val playing = state.isLoaded && playback.isPlaying
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.weight(1f), contentAlignment = Alignment.CenterStart) { SpeedMenu() }
        SkipButton(if (state.timed) Icons.Filled.SkipPrevious else Back15, tr(if (state.timed) "Previous line" else "Back 15 seconds"), state.isLoaded) {
            if (state.timed) playback.previousLine() else playback.skip(-15.0)
        }
        IconButton(
            onClick = {
                if (state.isLoaded) {
                    if (!playback.isPlaying) state.onResume()
                    playback.toggle()
                } else state.onPlay()
            },
            Modifier.padding(horizontal = 14.dp).size(56.dp).testTag("player.play"),
            colors = IconButtonDefaults.iconButtonColors(containerColor = theme.accentColor, contentColor = theme.onAccentColor),
            shape = CircleShape,
        ) {
            Icon(if (playing) Icons.Filled.Pause else Icons.Filled.PlayArrow, tr(if (playing) "Pause" else "Play"), Modifier.size(34.dp))
            if (state.isLoaded && playback.isWaiting) CircularProgressIndicator(Modifier.size(50.dp), color = theme.onAccentColor, strokeWidth = 2.dp)
        }
        SkipButton(if (state.timed) Icons.Filled.SkipNext else Forward15, tr(if (state.timed) "Next line" else "Forward 15 seconds"), state.isLoaded) {
            if (state.timed) playback.nextLine() else playback.skip(15.0)
        }
        Box(Modifier.weight(1f), contentAlignment = Alignment.CenterEnd) { if (state.timed) FollowButton() }
    }
}

@Composable
private fun SkipButton(icon: ImageVector, label: String, enabled: Boolean, onClick: () -> Unit) {
    val theme = LocalAppTheme.current
    IconButton(onClick, Modifier.size(48.dp), enabled, IconButtonDefaults.iconButtonColors(contentColor = theme.accentColor)) {
        Icon(icon, label, Modifier.size(28.dp))
    }
}

@Composable
private fun FollowButton() {
    val theme = LocalAppTheme.current
    val settings = LocalApp.current.settings
    val on = settings.followAlong
    val label = tr("Follow along")
    val state = tr(if (on) "On" else "Off")
    TextButton({ settings.followAlong = !on }, Modifier.testTag("player.follow").clearAndSetSemantics {
        contentDescription = label
        stateDescription = state
        role = Role.Switch
        onClick { settings.followAlong = !settings.followAlong; true }
    }, contentPadding = PaddingValues(horizontal = 4.dp)) {
        Icon(if (on) Icons.Filled.CheckCircle else Icons.Outlined.RadioButtonUnchecked, null, Modifier.size(20.dp), tint = theme.accentColor)
        // Smaller rather than cut off where the word is long or the text large.
        Text(tr("Follow"), Modifier.padding(start = 4.dp), color = theme.accentColor, style = Type.caption, maxLines = 1,
            autoSize = TextAutoSize.StepBased(minFontSize = 7.sp, maxFontSize = 12.sp, stepSize = 0.5.sp))
    }
}

@Composable
private fun SpeedMenu() {
    val theme = LocalAppTheme.current
    val playback = LocalApp.current.playback
    var open by remember { mutableStateOf(false) }
    val label = tr("Speed")
    val now = speedLabel(playback.speed)
    Box {
        TextButton({ open = true }, Modifier.semantics { contentDescription = label; stateDescription = now }) {
            Text(now, color = theme.accentColor, style = Type.subheadline, fontWeight = FontWeight.SemiBold, maxLines = 1)
        }
        DropdownMenu(open, { open = false }, containerColor = theme.cardBackgroundColor) {
            for (speed in PlaybackLogic.speeds) CheckItem(speedLabel(speed), speed == playback.speed) {
                open = false
                playback.changeSpeed(speed)
            }
        }
    }
}

/** 0.25x, 0.5x, 1x, 2x */
private fun speedLabel(speed: Float): String = (if (speed % 1f == 0f) speed.toInt().toString() else speed.toString()) + "x"

/** A choice in a menu, with a check on the one in use. */
@Composable
private fun CheckItem(text: String, chosen: Boolean, onClick: () -> Unit) {
    val theme = LocalAppTheme.current
    DropdownMenuItem({ Text(text, color = theme.primaryTextColor) }, onClick, Modifier.semantics { selected = chosen },
        trailingIcon = if (chosen) { { Icon(Icons.Filled.Check, null, tint = theme.accentColor) } } else null)
}

/** The voice, with a menu to change it, and Add a family voice at its end on a bani. */
@Composable
private fun VoiceButton(state: PlayerBarState) {
    val theme = LocalAppTheme.current
    var open by remember { mutableStateOf(false) }
    if (state.voices.size <= 1 && state.onAddFamilyVoice == null) {
        Text(tr(state.voice.name), color = theme.secondaryTextColor, style = Type.caption)
        return
    }
    Box {
        OutlinedButton({ open = true }, border = BorderStroke(1.dp, theme.accentColor.copy(alpha = 0.5f))) {
            Text(tr("Voice: %@", tr(state.voice.name)), Modifier.weight(1f, fill = false), color = theme.accentColor, style = Type.footnote,
                fontWeight = FontWeight.Medium, textAlign = TextAlign.Center)
            Icon(Icons.Filled.KeyboardArrowDown, null, Modifier.size(18.dp), tint = theme.accentColor)
        }
        DropdownMenu(open, { open = false }, containerColor = theme.cardBackgroundColor) {
            for (voice in state.voices) CheckItem(tr(voice.name), voice.id == state.voice.id) {
                open = false
                state.onChooseVoice(voice.id)
            }
            if (state.onAddFamilyVoice != null) {
                HorizontalDivider(color = theme.secondaryTextColor.copy(alpha = 0.2f))
                DropdownMenuItem({ Text(tr("Add a family voice"), color = theme.primaryTextColor) }, { open = false; state.onAddFamilyVoice() },
                    leadingIcon = { Icon(Icons.Filled.Add, null, tint = theme.accentColor) })
            }
        }
    }
}

/** The slider and the times beside it. The only part of the screen that reads the clock. */
@Composable
private fun Position() {
    val theme = LocalAppTheme.current
    val playback = LocalApp.current.playback
    /** Where the finger is, while it's on the slider. */
    var dragged by remember { mutableStateOf<Float?>(null) }
    val length = maxOf(1.0, playback.duration)
    val shown = dragged?.toDouble() ?: playback.time.coerceIn(0.0, length)
    val label = tr("Position")
    Column(Modifier.widthIn(max = 720.dp)) {
        Slider(
            value = shown.toFloat(), onValueChange = { dragged = it }, valueRange = 0f..length.toFloat(),
            onValueChangeFinished = { dragged?.let { playback.seek(it.toDouble()) }; dragged = null },
            // For a screen reader: 15 seconds a swipe, and a new time only that often, so it doesn't talk over the paath.
            modifier = Modifier.heightIn(max = 36.dp).testTag("player.position").clearAndSetSemantics {
                val told = (shown / SKIP).toInt() * SKIP
                contentDescription = label
                stateDescription = clock(told)
                progressBarRangeInfo = ProgressBarRangeInfo(told.toFloat(), 0f..length.toFloat(), maxOf(0, (length / SKIP).toInt() - 1))
                setProgress { playback.seek(it.toDouble()); true }
            },
            colors = SliderDefaults.colors(theme.accentColor, theme.accentColor, inactiveTrackColor = theme.secondaryTextColor.copy(alpha = 0.3f)),
        )
        Row(Modifier.clearAndSetSemantics {}) {
            Text(clock(shown), color = theme.secondaryTextColor, style = Type.caption)
            Spacer(Modifier.weight(1f))
            Text("-" + clock(maxOf(0.0, playback.duration - shown)), color = theme.secondaryTextColor, style = Type.caption)
        }
    }
}

private const val SKIP = 15.0

/** 4:05, or 1:04:05 */
fun clock(seconds: Double): String {
    val s = seconds.toInt()
    return if (s >= 3600) "%d:%02d:%02d".format(Locale.ROOT, s / 3600, s / 60 % 60, s % 60) else "%d:%02d".format(Locale.ROOT, s / 60, s % 60)
}

/** Shown above a reader's player when something else is playing, so there's always a way to stop it. */
@Composable
fun PlayingElsewhere(atTheBottom: Boolean = false) {
    val theme = LocalAppTheme.current
    val playback = LocalApp.current.playback
    val now = playback.now ?: return
    Row(Modifier.fillMaxWidth().background(theme.cardBackgroundColor)
        // With no player under it, it keeps clear of Android's own buttons.
        .windowInsetsPadding(WindowInsets.safeDrawing.only(if (atTheBottom) WindowInsetsSides.Horizontal + WindowInsetsSides.Bottom else WindowInsetsSides.Horizontal))
        .padding(horizontal = 16.dp),
        verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.AutoMirrored.Filled.VolumeUp, null, Modifier.size(20.dp), tint = theme.accentColor)
        Text(tr("Playing: %@", now.title), Modifier.weight(1f).padding(start = 8.dp), color = theme.secondaryTextColor, style = Type.footnote,
            maxLines = 1, overflow = TextOverflow.Ellipsis)
        TextButton(playback::pause) { Text(tr("Pause"), color = theme.accentColor, style = Type.footnote, fontWeight = FontWeight.SemiBold) }
    }
}
