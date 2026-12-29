package com.omspark.amritbani.ui.settings

import android.text.format.Formatter
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import com.omspark.amritbani.data.AudioCatalog
import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.downloads.Downloads
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.theme.LocalAppTheme
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.ui.AppScreen
import com.omspark.amritbani.ui.Ask
import com.omspark.amritbani.ui.CardDivider
import com.omspark.amritbani.ui.CardList
import com.omspark.amritbani.ui.CardRow
import com.omspark.amritbani.ui.CardSection
import com.omspark.amritbani.ui.LocalApp
import com.omspark.amritbani.ui.Type
import com.omspark.amritbani.ui.deviceName
import com.omspark.amritbani.ui.loaded
import com.omspark.amritbani.ui.WatchDownloads
import com.omspark.amritbani.ui.tr
import kotlinx.coroutines.delay
import kotlinx.coroutines.yield

/** One row: a reciter's daily banis, or a whole [book] ("G" or "D") in one voice. */
private class Group(val id: String, val voice: String, val book: String?, val banis: Int, val tracks: List<AudioTrack>) {
    val total = tracks.sumOf { it.bytes }
}

/** What a row says and offers: the bytes on the phone, whether it's downloading, and how many recordings didn't come. */
private class RowState(val stored: Long, val waiting: Boolean, val missed: Int)

/** Download was tapped with too little room for it. */
private class NoRoom(val group: Group, val needed: Long, val room: Long)

/** Left free for the phone when a download is asked for. */
private const val SPARE = 300_000_000L

/**
 * Settings, Downloads, as iOS's DownloadsView: keep any voice on the phone for listening without the internet. Each
 * reciter and each whole book downloads in one go, over Wi-Fi, after a check that the phone has room for it.
 */
@Composable
fun DownloadsScreen() {
    val app = LocalApp.current
    val downloads = app.downloads
    val size = sizes()
    val device = deviceName()
    val banis = remember { baniGroups(app.data.audio) }
    val books by loaded {
        app.data.audio.books.mapNotNull { summary ->
            app.data.book(summary.key)?.let { b -> Group(b.key, b.voice, b.source, 0, b.recordings.map { AudioTrack(b, it) }) }
        }
    }
    val groups = banis + books.orEmpty()
    var rows by remember { mutableStateOf(emptyMap<String, RowState>()) }
    var free by remember { mutableStateOf<Long?>(null) }
    var removing by remember { mutableStateOf<Group?>(null) }
    var noRoom by remember { mutableStateOf<NoRoom?>(null) }

    // Again as files land, fail or are asked for. It looks at files, so it's done here and not while drawing, with a
    // pause after each row: a whole book can be 1,430 of them.
    LaunchedEffect(groups, downloads.changes, downloads.queued, downloads.failed) {
        free = downloads.freeBytes
        for (g in groups) {
            rows = rows + (g.id to rowState(g, downloads))
            yield()
        }
    }

    // Bytes still arriving are only looked at while this screen is in front.
    val downloading = rows.values.any { it.waiting }
    if (downloading) WatchDownloads()

    fun start(g: Group, stored: Long) {
        // What's already on its way needs its room too.
        val room = downloads.freeBytes - downloads.queuedBytes - SPARE
        val needed = g.total - stored
        if (room < needed) noRoom = NoRoom(g, needed, maxOf(0, room)) else downloads.downloadAll(g.tracks, app.data.audio.baseUrl)
    }

    @Composable fun Rows(list: List<Group>) = list.forEachIndexed { i, g ->
        if (i > 0) CardDivider()
        val state = rows[g.id]
        GroupRow(g, state, size, onDownload = { start(g, state?.stored ?: 0) }, onStop = { downloads.stopAll(g.tracks) }, onRemove = { removing = g })
    }

    AppScreen(tr("Downloads")) { padding ->
        CardList(padding) {
            item { CardSection(header = tr("Daily banis")) { Rows(banis) } }
            books?.takeIf { it.isNotEmpty() }?.let { item { CardSection(header = tr("Whole books")) { Rows(it) } } }

            if (app.hasSpeech) item { CardSection(header = tr("Find by listening")) { ModelRow(size) } }

            free?.let {
                item {
                    CardSection(footer = tr("Downloads wait for Wi-Fi. They keep going when the %@ is locked, faster while it's charging. Free space on this %@: %@.", device, device, size(it))) {}
                }
            }
        }
    }

    removing?.let { g ->
        RemoveQuestion(tr("Remove %@ (%@) from this %@?", title(g), detail(g), device),
            tr("It will play from the internet again. You can download it here again."), onClose = { removing = null }) { downloads.removeAll(g.tracks) }
    }
    noRoom?.let { n ->
        val theme = LocalAppTheme.current
        AlertDialog(
            onDismissRequest = { noRoom = null }, containerColor = theme.cardBackgroundColor,
            title = { Text(tr("Not enough space"), color = theme.primaryTextColor, style = Type.headline) },
            text = {
                Text(tr("%@ (%@) needs %@. There's room for %@. That counts what's already downloading. It also leaves 300 MB free for the %@.",
                    title(n.group), detail(n.group), size(n.needed), size(n.room), device), color = theme.primaryTextColor, style = Type.subheadline)
            },
            confirmButton = { TextButton({ noRoom = null }) { Text(tr("OK"), color = theme.accentColor, style = Type.subheadline) } },
        )
    }
}

/** One row for each daily-bani voice, the default voice first. */
private fun baniGroups(audio: AudioCatalog): List<Group> = audio.tracks.groupBy { it.voiceId }
    .toSortedMap(compareBy({ if (it == PlaybackLogic.DEFAULT_VOICE_ID) 0 else 1 }, { it }))
    .map { (id, tracks) -> Group("voice.$id", tracks[0].voice, null, tracks.distinctBy { it.bani }.size, tracks) }

private fun rowState(g: Group, downloads: Downloads): RowState {
    val waiting = g.tracks.any { it.track in downloads.queued }
    if (!waiting) downloads.forgetShown(g.id)
    // Given up on after every try, and not kept since by playing them.
    val missed = if (waiting) 0 else g.tracks.count { it.track in downloads.failed && downloads.localFile(it) == null }
    return RowState(downloads.bytesStored(g.tracks), waiting, missed)
}

@Composable
private fun title(g: Group): String = if (g.book == null) tr(g.voice) else LocalApp.current.recordings.bookName(g.book)

@Composable
private fun detail(g: Group): String = if (g.book == null) tr("%lld banis", g.banis) else tr(g.voice)

/** A voice's or a book's words, with its buttons beside them, or under them when the text is large. */
@Composable
private fun GroupRow(g: Group, state: RowState?, size: (Long) -> String, onDownload: () -> Unit, onStop: () -> Unit, onRemove: () -> Unit) {
    val theme = LocalAppTheme.current
    val device = deviceName()
    val title = title(g)

    @Composable fun Buttons() {
        if (state == null) return
        if (state.waiting) RowButton(tr("Stop"), title, onClick = onStop)
        else {
            if (state.stored < g.total) RowButton(tr("Download"), title, onClick = onDownload)
            if (state.stored > 0) RowButton(tr("Remove"), title, theme.secondaryTextColor, onRemove)
        }
    }

    @Composable fun GroupWords(modifier: Modifier = Modifier) = Words(title, tr("%@ · %@", detail(g), size(g.total)), modifier) {
        when {
            state == null -> {}
            // On mobile data or a hotspot it waits for Wi-Fi.
            state.waiting -> DownloadingLine(g, state.stored, size)
            state.stored == g.total -> Text(tr("On this %@", device), color = theme.accentColor, style = Type.caption)
            state.stored > 0 -> Text(tr("%@ of %@ on this %@", size(state.stored), size(g.total), device), color = theme.secondaryTextColor, style = Type.caption)
        }
        if (state != null && state.missed > 0) {
            Text(tr("%lld recordings didn't download. Tap Download to try again.", state.missed), Modifier.testTag("downloads.missed.${g.id}"),
                color = theme.primaryTextColor, style = Type.caption)
        }
    }

    CardRow(chevron = false) {
        // Side by side, large text would break a word like Download in two.
        if (LocalDensity.current.fontScale >= 1.3f) Column(Modifier.weight(1f)) {
            GroupWords()
            FlowRow { Buttons() }
        } else {
            GroupWords(Modifier.weight(1f))
            Buttons()
        }
    }
}

/** A row's name, its size, and how its download stands, read out together. */
@Composable
private fun Words(title: String, detail: String, modifier: Modifier = Modifier, status: @Composable () -> Unit) {
    val theme = LocalAppTheme.current
    Column(modifier.semantics(mergeDescendants = true) {}, Arrangement.spacedBy(2.dp)) {
        Text(title, color = theme.primaryTextColor, style = Type.headline)
        Text(detail, color = theme.secondaryTextColor, style = Type.caption)
        status()
    }
}

/** The speech model's row, in the same words as the recordings' rows. */
@Composable
private fun ModelRow(size: (Long) -> String) {
    val theme = LocalAppTheme.current
    val app = LocalApp.current
    val device = deviceName()
    val title = tr("Find by listening")
    val total = size(KirtanModelStore.FILE.bytes)
    val state = app.model.state
    var removing by remember { mutableStateOf(false) }
    var shortOfSpace by remember { mutableStateOf<String?>(null) }
    if (state is KirtanModelStore.State.Downloading) WatchDownloads()
    CardRow(chevron = false) {
        Words(title, total, Modifier.weight(1f)) {
            when (state) {
                is KirtanModelStore.State.Downloading -> {
                    val done = size((state.share * KirtanModelStore.FILE.bytes).toLong())
                    Text(if (state.waitingForWiFi) tr("Waiting for Wi-Fi: %@ of %@", done, total) else tr("Downloading: %@ of %@", done, total),
                        color = if (state.waitingForWiFi) theme.secondaryTextColor else theme.accentColor, style = Type.caption)
                }
                KirtanModelStore.State.Ready -> Text(tr("On this %@", device), color = theme.accentColor, style = Type.caption)
                KirtanModelStore.State.Failed -> Text(tr("This couldn't start. Try again."), color = theme.primaryTextColor, style = Type.caption)
                KirtanModelStore.State.Absent -> {}
            }
        }
        when (state) {
            is KirtanModelStore.State.Downloading -> RowButton(tr("Stop"), title, onClick = app.model::stop)
            KirtanModelStore.State.Ready -> RowButton(tr("Remove"), title, theme.secondaryTextColor) { removing = true }
            else -> RowButton(tr("Download"), title) {
                shortOfSpace = app.model.shortOfSpace(device)
                if (shortOfSpace == null) app.model.download()
            }
        }
    }
    if (removing) RemoveQuestion(tr("Remove %@ (%@) from this %@?", title, total, device), onClose = { removing = false }, onRemove = app.model::remove)
    shortOfSpace?.let { Ask(tr("Not enough space"), it, tr("OK"), {}) { shortOfSpace = null } }
}

/** What has arrived so far. On its own, so the bytes arriving redraw this one line and not the list. */
@Composable
private fun DownloadingLine(g: Group, stored: Long, size: (Long) -> String) {
    val theme = LocalAppTheme.current
    val downloads = LocalApp.current.downloads
    val bytes by produceState(stored, downloads.progressTick, downloads.changes) { value = downloads.bytesShown(g.tracks, g.id) }
    val (done, all) = size(bytes) to size(g.total)
    Text(if (downloads.onWiFi) tr("Downloading: %@ of %@", done, all) else tr("Waiting for Wi-Fi: %@ of %@", done, all),
        Modifier.testTag("downloads.progress.${g.id}"), color = if (downloads.onWiFi) theme.accentColor else theme.secondaryTextColor, style = Type.caption)
}

/** A row's text button. The screen reader also says which row it's for. */
@Composable
private fun RowButton(label: String, row: String, color: Color = LocalAppTheme.current.accentColor, onClick: () -> Unit) {
    TextButton(onClick, Modifier.semantics { contentDescription = "$label, $row" }) {
        Text(label, color = color, style = Type.subheadline, fontWeight = FontWeight.Medium)
    }
}

/** A size such as 128 MB, counted in thousands as on the iPhone, in the app's language. */
@Composable
private fun sizes(): (Long) -> String {
    val context = LocalContext.current
    val configuration = LocalConfiguration.current
    val localized = remember(context, configuration) { context.createConfigurationContext(configuration) }
    return { Formatter.formatShortFileSize(localized, it) }
}

/** Asks before removing something from the phone. */
@Composable
internal fun RemoveQuestion(question: String, detail: String? = null, onClose: () -> Unit, onRemove: () -> Unit) {
    val theme = LocalAppTheme.current
    AlertDialog(
        onDismissRequest = onClose, containerColor = theme.cardBackgroundColor,
        title = { Text(question, color = theme.primaryTextColor, style = Type.headline) },
        text = detail?.let { { Text(it, color = theme.primaryTextColor, style = Type.subheadline) } },
        confirmButton = { TextButton({ onClose(); onRemove() }) { Text(tr("Remove"), color = theme.slippedColor, style = Type.subheadline) } },
        dismissButton = { TextButton(onClose) { Text(tr("Cancel"), color = theme.accentColor, style = Type.subheadline) } },
    )
}
