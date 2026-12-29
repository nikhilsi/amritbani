package com.omspark.amritbani.downloads

import android.app.DownloadManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.Uri
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.logic.DownloadProgress
import com.omspark.amritbani.logic.PlaybackLogic
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * Recordings kept on the phone, as iOS's DownloadStore.swift. Files live by their path on the server, and one counts
 * only at its full size. There are two ways in:
 * - What's playing is kept as it plays, one file at a time, on any network.
 * - A voice, a whole book or the speech model, asked for in Settings, goes through Android's own DownloadManager on
 *   Wi-Fi, which carries on with the app closed. Only a few files are handed over at once; as each one lands,
 *   DownloadReceiver wakes the app to hand over the next. What's still wanted is kept in a small file.
 *
 * Used on the main thread only.
 */
class Downloads(private val app: AmritBaniApp) {
    /** A file asked for in Settings. [id] is DownloadManager's, once it's handed over. */
    @Serializable
    private data class Wanted(val track: Int, val bytes: Long, val file: String, val url: String, val id: Long? = null, val tries: Int = 1,
        /** Handed over at once, whatever else is waiting: the speech model, which someone is waiting for. */ val first: Boolean = false)

    private val base: File = app.getExternalFilesDir(null) ?: app.filesDir
    private val root = File(base, "Audio")
    /** Files still arriving, so a half one never sits where a whole one belongs. */
    private val incoming = File(base, INCOMING)
    private val list = File(app.noBackupFilesDir, "downloads.json")
    private val manager = app.getSystemService(DownloadManager::class.java)
    private val prefs = app.settings.prefs

    private val disk = Dispatchers.IO.limitedParallelism(1)
    private var saving: Job? = null
    @Volatile private var wanted: List<Wanted> = runCatching { Json.decodeFromString<List<Wanted>>(list.readText()) }.getOrDefault(emptyList())

    /** Tracks asked for in Settings and not here yet. */
    var queued by mutableStateOf(wanted.mapTo(HashSet()) { it.track } as Set<Int>); private set
    /** Goes up when a file lands or is removed, so screens that show storage refresh. */
    var changes by mutableIntStateOf(0); private set
    /** Goes up as bytes arrive while a screen is watching. */
    var progressTick by mutableIntStateOf(0); private set
    /** Recordings that didn't download after every try, until they're asked for again. */
    var failed by mutableStateOf(prefs.getStringSet("downloads.failed", null).orEmpty().mapNotNullTo(HashSet()) { it.toIntOrNull() } as Set<Int>)
        private set
    /** On a connection that costs nothing by the megabyte: whole downloads run only then. */
    var onWiFi by mutableStateOf(false); private set

    private val received = HashMap<Int, Long>()
    /** What each Downloads row showed last, so its line never goes back. */
    private val shown = HashMap<String, Long>()
    /** Whether each track's file is whole on the phone, checked once. */
    private val known = HashMap<Int, Boolean>()

    // Playing ahead
    private var waiting = ArrayDeque<Pair<AudioTrack, String>>()
    private var job: Job? = null
    private var active: Int? = null
    @Volatile private var activeBytes = 0L
    /** Removed in Settings: what's still playing doesn't bring them back. */
    private var removedWhilePlaying: Set<Int> = emptySet()

    init {
        val connectivity = app.getSystemService(ConnectivityManager::class.java)
        onWiFi = connectivity.getNetworkCapabilities(connectivity.activeNetwork)?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) == true
        connectivity.registerDefaultNetworkCallback(object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) =
                set(capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED))
            override fun onLost(network: Network) = set(false)
            private fun set(on: Boolean) { app.scope.launch { onWiFi = on } }
        })
    }

    private fun path(track: AudioTrack) = File(root, track.file)

    /** The track's file, when it's whole. */
    fun localFile(track: AudioTrack): File? {
        val file = path(track)
        return file.takeIf { known.getOrPut(track.track) { file.length() == track.bytes } }
    }

    // Playing ahead

    /**
     * Keep these, in this order, in place of whatever was waiting: what the listener plays now is what's worth keeping.
     * One downloading now carries on only when it's still first.
     */
    fun playAhead(tracks: List<AudioTrack>, baseUrl: String) {
        val handedOver = wanted.filter { it.id != null }.mapTo(HashSet()) { it.track }
        val next = tracks.filter { localFile(it) == null && it.track !in handedOver && it.track !in removedWhilePlaying }
        if (active != null && next.firstOrNull()?.track != active) stopPlayAhead()
        waiting = next.filter { it.track != active }.mapTo(ArrayDeque()) { it to baseUrl + it.file }
        startNext()
    }

    /** One file now, for a lesson, ahead of whatever was waiting. One asked for in Settings is left to that. */
    fun fetchNow(track: AudioTrack, baseUrl: String) {
        removedWhilePlaying = removedWhilePlaying - track.track
        playAhead(listOf(track), baseUrl)
    }

    fun isFetching(track: AudioTrack): Boolean = active == track.track || waiting.any { it.first.track == track.track }

    /** The share of a file that has arrived so far. */
    fun share(track: AudioTrack): Float =
        (if (active == track.track) activeBytes else received[track.track] ?: 0L).toFloat() / maxOf(1, track.bytes)

    /** Something new is playing: what was removed before it may be kept again. */
    fun allowPlayAhead() { removedWhilePlaying = emptySet() }

    private fun stopPlayAhead() {
        job?.cancel()
        job = null
        active = null
    }

    private fun startNext() {
        if (job?.isActive == true) return
        job = app.scope.launch {
            while (true) {
                val (track, url) = waiting.removeFirstOrNull() ?: break
                if (localFile(track) != null || wanted.any { it.track == track.track && it.id != null }) continue
                active = track.track
                activeBytes = 0
                val file = withContext(Dispatchers.IO) { fetch(url, track) { activeBytes = it } }
                active = null
                if (file != null && track.track !in removedWhilePlaying) put(file, track.track, track.file) else file?.delete()
                handOver()              // it may have been asked for in Settings meanwhile
            }
        }
    }

    /** One file into [incoming], or null when it didn't come whole. */
    private suspend fun fetch(url: String, track: AudioTrack, progress: (Long) -> Unit): File? {
        val file = File(incoming, "ahead-${track.track}-${System.nanoTime()}")
        val context = currentCoroutineContext()
        var whole = false
        try {
            incoming.mkdirs()
            val connection = URL(url).openConnection() as HttpURLConnection
            connection.connectTimeout = 15_000
            connection.readTimeout = 30_000
            try {
                if (connection.responseCode != 200) return null
                connection.inputStream.use { from ->
                    file.outputStream().use { to ->
                        val buffer = ByteArray(1 shl 16)
                        var total = 0L
                        while (true) {
                            context.ensureActive()
                            val n = from.read(buffer)
                            if (n < 0) break
                            to.write(buffer, 0, n)
                            total += n
                            progress(total)
                        }
                        whole = total == track.bytes
                    }
                }
            } finally {
                connection.disconnect()
            }
        } catch (e: java.io.IOException) {
            Log.i(TAG, "Playing ahead stopped for ${track.file}: ${e.message}")
        } finally {
            if (!whole) file.delete()
        }
        return file.takeIf { whole }
    }

    /** Moves an arrived file to its place. False when it can't. */
    private fun put(file: File, track: Int, path: String): Boolean {
        val target = File(root, path)
        target.parentFile?.mkdirs()
        target.delete()
        val moved = file.renameTo(target)
        if (moved) {
            known.remove(track)
            if (track in failed) markFailed(failed - track)
            changes += 1
        }
        return moved
    }

    // Whole downloads, asked for in Settings

    fun downloadAll(tracks: List<AudioTrack>, baseUrl: String, first: Boolean = false) {
        val ids = tracks.mapTo(HashSet()) { it.track }
        markFailed(failed - ids)
        removedWhilePlaying = removedWhilePlaying - ids
        val have = wanted.mapTo(HashSet()) { it.track }
        update(wanted + tracks.filter { it.track !in have && localFile(it) == null }
            .map { Wanted(it.track, it.bytes, it.file, baseUrl + it.file, first = first) })
        handOver()
    }

    /** Gives DownloadManager the next files, a few at a time. */
    private fun handOver() {
        var free = maxOf(0, AT_ONCE - wanted.count { it.id != null })
        if (free == 0 && wanted.none { it.first && it.id == null }) return
        update(wanted.mapNotNull { w ->
            when {
                (free == 0 && !w.first) || w.id != null || w.track == active -> w
                File(root, w.file).length() == w.bytes -> null          // it landed meanwhile, by playing
                else -> {
                    if (free > 0) free -= 1
                    enqueue(w)?.let { w.copy(id = it) } ?: w
                }
            }
        })
    }

    private fun enqueue(w: Wanted): Long? = runCatching {
        val name = "${w.track}-${System.nanoTime()}"
        incoming.mkdirs()
        val request = DownloadManager.Request(Uri.parse(w.url))
            .setAllowedOverMetered(false)               // a whole book is gigabytes: Wi-Fi only
            .setAllowedOverRoaming(false)
            // One quiet notification for all of them while they run. Hidden ones stop while the phone sleeps.
            .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
            .setTitle("AmritBani")
            .setDestinationInExternalFilesDir(app, INCOMING, name)
        manager.enqueue(request)
    }.onFailure { Log.w(TAG, "Couldn't hand over ${w.file}", it) }.getOrNull()

    /** Looks at every file handed over: puts the whole ones in place, tries failed ones again, and hands over the next. */
    fun check() {
        val ids = wanted.mapNotNull { it.id }
        if (ids.isNotEmpty()) {
            val states = HashMap<Long, State>()
            // The provider can be missing for a moment while Android updates it.
            val cursor = runCatching { manager.query(DownloadManager.Query().setFilterById(*ids.toLongArray())) }.getOrNull() ?: return
            cursor.use { c ->
                val id = c.getColumnIndexOrThrow(DownloadManager.COLUMN_ID)
                val status = c.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS)
                val reason = c.getColumnIndexOrThrow(DownloadManager.COLUMN_REASON)
                val soFar = c.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR)
                val uri = c.getColumnIndexOrThrow(DownloadManager.COLUMN_LOCAL_URI)
                while (c.moveToNext()) {
                    states[c.getLong(id)] = State(c.getInt(status), c.getInt(reason), c.getLong(soFar), c.getString(uri)?.let { Uri.parse(it).path })
                }
            }
            // Android has no record of one: Cancel in its notification. That stops them all, as Stop does.
            if (wanted.any { it.id != null && it.id !in states && File(root, it.file).length() != it.bytes }) {
                update(emptyList())
                manager.remove(*ids.toLongArray())
                return
            }
            val again = mutableListOf<Wanted>()
            val left = wanted.mapNotNull { w ->
                val state = states[w.id ?: return@mapNotNull w] ?: return@mapNotNull null       // it's in its place already
                received[w.track] = maxOf(received[w.track] ?: 0, state.bytes)
                when (state.status) {
                    DownloadManager.STATUS_SUCCESSFUL -> {
                        val file = state.path?.let(::File)
                        val landed = file != null && file.length() == w.bytes && put(file, w.track, w.file)
                        // Android deletes finished downloads it still has a record of after 7 days.
                        manager.remove(w.id)
                        if (!landed) tryAgain(w)?.let(again::add)
                        null
                    }
                    DownloadManager.STATUS_FAILED -> {
                        manager.remove(w.id)
                        // No room: trying again wouldn't help.
                        if (state.reason == DownloadManager.ERROR_INSUFFICIENT_SPACE) markFailed(failed + w.track)
                        else tryAgain(w)?.let(again::add)
                        null
                    }
                    else -> w
                }
            }
            // One that failed goes to the end of the line.
            if (again.isNotEmpty() || left != wanted) update(left + again)
        }
        handOver()
    }

    private class State(val status: Int, val reason: Int, val bytes: Long, val path: String?)

    private fun tryAgain(w: Wanted): Wanted? {
        received.remove(w.track)
        val next = DownloadProgress.nextTry(w.tries)
        if (next == null) markFailed(failed + w.track)
        return next?.let { w.copy(id = null, tries = it) }
    }

    /** Stop these downloads. */
    fun stopAll(tracks: List<AudioTrack>) {
        val ids = tracks.mapTo(HashSet()) { it.track }
        val gone = wanted.filter { it.track in ids }
        update(wanted - gone.toSet())       // first, so the message each one sends as it stops finds nothing to try again
        gone.mapNotNull { it.id }.takeIf { it.isNotEmpty() }?.let { manager.remove(*it.toLongArray()) }     // their files too
        markFailed(failed - ids)
        handOver()
    }

    /** Stop and delete these tracks' files, and stop what's playing from bringing them back. */
    fun removeAll(tracks: List<AudioTrack>) {
        stopAll(tracks)
        val ids = tracks.mapTo(HashSet()) { it.track }
        removedWhilePlaying = removedWhilePlaying + ids
        waiting.removeAll { it.first.track in ids }
        if (active in ids) {
            stopPlayAhead()
            startNext()
        }
        tracks.forEach {
            path(it).delete()
            known[it.track] = false
        }
        changes += 1
    }

    /**
     * At launch: finish what landed while the app was closed, and remove files this version no longer lists. An update
     * that moves a recording would otherwise leave the old file on the phone for good. [listed] is every file the app
     * can play, or null when that can't be told.
     */
    fun atLaunch(listed: Set<String>?) {
        if (listed != null) {
            val gone = wanted.filter { it.file !in listed }
            gone.mapNotNull { it.id }.takeIf { it.isNotEmpty() }?.let { manager.remove(*it.toLongArray()) }
            if (gone.isNotEmpty()) update(wanted - gone.toSet())
        }
        check()
        val inUse = wanted.any { it.id != null } || active != null
        app.scope.launch {
            val removed = withContext(Dispatchers.IO) {
                if (!inUse) incoming.listFiles()?.forEach { it.delete() }           // halves left by a closed app
                if (listed == null) 0 else PlaybackLogic.unlistedFiles(root, listed).count { it.delete() }
            }
            if (removed > 0) {
                known.clear()
                changes += 1
            }
        }
    }

    // What the Downloads screen shows

    /** A screen is watching: look again, for the bytes still arriving. */
    fun watch() {
        check()
        progressTick += 1
    }

    /** What's here and what has arrived so far. [row] keeps its last figure, so the line never goes back. */
    fun bytesShown(tracks: List<AudioTrack>, row: String): Long {
        val stored = tracks.filter { localFile(it) != null }.mapTo(HashSet()) { it.track }
        val arriving = HashMap(received)
        active?.let { arriving[it] = maxOf(arriving[it] ?: 0, activeBytes) }
        val bytes = DownloadProgress.bytes(tracks.map { DownloadProgress.Recording(it.track, it.bytes) }, stored, arriving, shown[row] ?: 0)
        shown[row] = bytes
        return bytes
    }

    /** The row isn't downloading: its next download starts counting afresh. */
    fun forgetShown(row: String) { shown.remove(row) }

    fun bytesStored(tracks: List<AudioTrack>): Long = tracks.filter { localFile(it) != null }.sumOf { it.bytes }

    val queuedBytes: Long get() = wanted.sumOf { it.bytes }
    val freeBytes: Long get() = base.usableSpace

    private fun update(list: List<Wanted>) {
        if (list == wanted) return
        wanted = list
        val tracks = list.mapTo(HashSet()) { it.track }
        if (tracks != queued) queued = tracks
        received.keys.retainAll(tracks)
        // A book's list is long, so it's written off the main thread, and only the latest one.
        saving = app.scope.launch(disk) {
            if (wanted !== list) return@launch
            val temporary = File(app.noBackupFilesDir, "downloads.json.new")
            temporary.writeText(Json.encodeToString(list))
            temporary.renameTo(this@Downloads.list)
        }
    }

    /** Returns once what's wanted is written down. */
    suspend fun saved() { saving?.join() }

    private fun markFailed(tracks: Set<Int>) {
        if (tracks == failed) return
        failed = tracks
        prefs.edit().putStringSet("downloads.failed", tracks.mapTo(HashSet()) { it.toString() }).apply()
    }

    private companion object {
        const val TAG = "AmritBani"
        const val INCOMING = "Incoming"
        /** Files handed to Android at once: enough to keep a fast connection busy, few enough that Stop is instant. */
        const val AT_ONCE = 6
    }
}

/** A file asked for in Settings landed or failed. Android starts the app for this when it's closed. */
class DownloadReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != DownloadManager.ACTION_DOWNLOAD_COMPLETE) return
        val app = AmritBaniApp.of(context)
        val pending = goAsync()                 // Android may close the app again as soon as this is done
        app.scope.launch {
            app.downloads.check()
            app.downloads.saved()
            pending.finish()
        }
    }
}
