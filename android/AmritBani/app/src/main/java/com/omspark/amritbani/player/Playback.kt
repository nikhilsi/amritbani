package com.omspark.amritbani.player

import android.content.ComponentName
import android.net.Uri
import androidx.annotation.OptIn
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.exoplayer.upstream.DefaultLoadErrorHandlingPolicy
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.ListenableFuture
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.data.TimingEntry
import com.omspark.amritbani.logic.Place
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.logic.LitWord
import com.omspark.amritbani.logic.SetPlace
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.state.PlaceStore
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Plays a bani's recording, or a set's or a book's recordings back to back, with their line timings: iOS's
 * PlaybackService.swift. The playlist lives here in plain Kotlin; ExoPlayer holds only the recording playing and the
 * next one, so the next is ready before this one ends. The lit row follows the audio clock. The place is saved every
 * few seconds, on pause, on a call and when the app goes to the background. The rules live in PlaybackLogic.
 *
 * One for the life of the process, held by the Application. The screens read it and call it straight, on the main
 * thread. PlaybackService puts it on the lock screen and keeps it going in the background.
 */
@OptIn(UnstableApi::class)
class Playback(private val app: AmritBaniApp) {
    data class NowPlaying(val track: AudioTrack, val baniId: Int, val title: String)

    /**
     * One recording in the playlist, with its timings. A book's come with none and get them from the playlist's
     * loader as each one comes up: Prof Sethi's book is 1,430 recordings.
     */
    data class Item(val track: AudioTrack, /** 0 for a book's recording. */ val baniId: Int, val title: String, val entries: List<TimingEntry>)

    /** The playlist: one item for a bani, one per bani for a set. */
    var items by mutableStateOf<List<Item>>(emptyList()); private set
    var index by mutableIntStateOf(0); private set
    /** The set or book playing, by key, when one is. */
    var setKey by mutableStateOf<String?>(null); private set
    var setName by mutableStateOf<String?>(null); private set

    val now: NowPlaying? get() = items.getOrNull(index)?.let { NowPlaying(it.track, it.baniId, it.title) }
    val entries: List<TimingEntry> get() = items.getOrNull(index)?.entries ?: emptyList()
    val hasNextBani get() = setKey != null && index + 1 < items.size
    val hasPreviousBani get() = setKey != null && index > 0

    /** Goes up when the listener moves to another bani in a set, so its screen follows even with Follow off. */
    var jumps by mutableIntStateOf(0); private set
    var isPlaying by mutableStateOf(false); private set
    /** The stream is buffering. */
    var isWaiting by mutableStateOf(false); private set
    /** It has waited 15 seconds: the player says it's waiting for the internet. */
    var stalled by mutableStateOf(false); private set
    var time by mutableDoubleStateOf(0.0); private set
    var duration by mutableDoubleStateOf(0.0); private set
    /** The row lit now, or null: before the first line, or on a line whose timing failed its check. */
    var litRow by mutableStateOf<Int?>(null); private set
    var litLineId by mutableStateOf<Int?>(null); private set
    /** The word being recited in the lit line. Only the lit line's view reads it. */
    var litWord by mutableStateOf<LitWord?>(null); private set
    /** The entry playing now, lit or not. */
    var playingRow by mutableStateOf<Int?>(null); private set
    var playingLineId by mutableStateOf<Int?>(null); private set
    /** A whole book is playing: its key is "book.G" or "book.D". */
    val isBook: Boolean get() = setKey?.startsWith("book.") == true
    /** A recording of a shabad is playing (#804). It isn't what Continue goes on with, and it keeps no place. */
    val isShabadRecording: Boolean get() = now?.let { it.baniId == 0 && FamilyVoices.isFamily(it.track.track) } == true
    /** The book is playing as the Sehaj Paath: its place is also kept apart. */
    var isSehaj by mutableStateOf(false); private set
    /** The book page that last started or resumed the playing. */
    var startedBy: Any? = null
    /** A plain sentence when the recording can't play. The next Play tries again. */
    var problem by mutableStateOf<String?>(null); private set
    var lastBani by mutableStateOf<Int?>(null); private set
    var lastSet by mutableStateOf<String?>(null); private set
    /**
     * A set or book played to its end, and nothing was chosen in it since: Play starts it again from its first
     * recording.
     */
    var startsOver by mutableStateOf(false); private set

    private val prefs = app.settings.prefs
    val places = PlaceStore(prefs)

    var speed by mutableStateOf(prefs.getFloat("playbackSpeed", 1f).takeIf { it in PlaybackLogic.speeds } ?: 1f); private set

    private val exo: ExoPlayer = ExoPlayer.Builder(app)
        // Music, not speech: for speech, every notification's sound would pause the paath.
        .setAudioAttributes(
            AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MUSIC).build(), true)
        .setHandleAudioBecomingNoisy(true)          // headphones out: pause, don't blare
        .setWakeMode(C.WAKE_MODE_NETWORK)           // the stream keeps coming with the screen off
        // A minute of tries before it gives up, so a dead spot on the road doesn't stop the paath for good.
        .setMediaSourceFactory(DefaultMediaSourceFactory(app).setLoadErrorHandlingPolicy(DefaultLoadErrorHandlingPolicy(15)))
        .build()
    /** What the lock screen and headphones see and press. */
    val sessionPlayer = SessionPlayer(exo, this)

    private var baseUrl = ""
    private var currentEntry: Int? = null
    /** The recording reached its end. Its place was cleared, and nothing is saved until it plays again. */
    private var finished = false
    private var lastSaved = 0L
    /** What's loaded hasn't asked for its downloads yet: the next Play does. */
    private var downloadsDue = false
    private var timingLoader: ((Int) -> List<TimingEntry>)? = null
    private var bookTitle: String? = null
    private var clock: Job? = null
    private var stallTimer: Job? = null
    private var controller: ListenableFuture<MediaController>? = null

    init {
        exo.playbackParameters = PlaybackParameters(speed)      // the voice keeps its pitch
        lastBani = places.lastBani
        lastSet = places.lastSet
        exo.addListener(Listener())
    }

    // Loading and controls

    /** Load one bani's recording at [startAt] seconds, and play when asked. */
    fun load(track: AudioTrack, baseUrl: String, timing: List<TimingEntry>, baniId: Int, title: String, startAt: Double, autoplay: Boolean) =
        load(listOf(Item(track, baniId, title, timing)), 0, null, null, baseUrl, startAt, autoplay)

    /** Load a playlist (a set or a book) at one of its items. */
    fun load(newItems: List<Item>, at: Int, key: String?, name: String?, baseUrl: String, startAt: Double, autoplay: Boolean,
             timing: ((Int) -> List<TimingEntry>)? = null, sehaj: Boolean = false) {
        saveNow()                       // what played before, with its own Sehaj Paath state
        isSehaj = sehaj
        this.baseUrl = baseUrl
        timingLoader = timing
        bookTitle = null
        items = newItems
        index = at.coerceIn(0, maxOf(0, newItems.size - 1))
        setKey = key
        setName = name
        finished = false
        startsOver = false
        restartStallTimer()
        if (items.isEmpty() || !makeItems(startAt)) return
        // Loaded paused (another voice or length chosen while paused): nothing downloads until it plays.
        app.downloads.allowPlayAhead()
        if (autoplay) downloadAhead()
        downloadsDue = !autoplay
        if (autoplay) play()
    }

    /** Fresh player items for the current recording, at [seconds], and the next one. Also how a failed stream is retried. */
    private fun makeItems(seconds: Double): Boolean {
        fillEntries(index)
        val item = mediaItem(index)
        if (item == null) {
            problem = app.strings.text("This recording is missing from the app.")
            return false
        }
        problem = null
        duration = items[index].track.duration ?: 0.0
        exo.setMediaItems(listOfNotNull(item, mediaItem(index + 1)), 0, (maxOf(0.0, seconds) * 1000).toLong())
        exo.prepare()
        moveClock(maxOf(0.0, seconds))
        return true
    }

    /** A family recording's file, else the downloaded file when there is one, else the stream. */
    private fun mediaItem(i: Int): MediaItem? {
        val item = items.getOrNull(i) ?: return null
        val uri = if (FamilyVoices.isFamily(item.track.track)) {
            // Only ever from the phone: a removed family recording has nowhere else to come from.
            Uri.fromFile(app.family.file(item.track.track) ?: return null)
        } else {
            app.downloads.localFile(item.track)?.let(Uri::fromFile) ?: Uri.parse(baseUrl + item.track.file)
        }
        return MediaItem.Builder().setUri(uri).setMediaId(item.track.track.toString()).setMediaMetadata(metadata(i)).build()
    }

    /** The lock screen's title, voice and set. */
    private fun metadata(i: Int): MediaMetadata {
        val item = items[i]
        return MediaMetadata.Builder()
            .setTitle((if (isBook && i == index) bookTitle else null) ?: item.title)
            .setArtist(app.strings.text(item.track.voice))
            .setAlbumTitle(setName ?: "AmritBani")
            .setArtworkUri(Uri.parse("asset:///now_playing.png"))
            .build()
    }

    private fun refreshMetadata() {
        val item = exo.currentMediaItem ?: return
        exo.replaceMediaItem(exo.currentMediaItemIndex, item.buildUpon().setMediaMetadata(metadata(index)).build())
    }

    private fun fillEntries(i: Int) {
        val item = items.getOrNull(i) ?: return
        val loader = timingLoader ?: return
        if (item.entries.isEmpty()) replaceItem(i, item.copy(entries = loader(item.track.track)))
    }

    private fun replaceItem(i: Int, item: Item) { items = items.toMutableList().also { it[i] = item } }

    /**
     * Keep the recordings on the phone, the one playing first, then the next, then the rest of a set. A book keeps
     * only the one playing and the next: the whole book downloads from Settings.
     */
    private fun downloadAhead() {
        downloadsDue = false
        if (index !in items.indices) return
        val order = if (isBook) items.subList(index, minOf(items.size, index + 2)) else items.drop(index) + items.take(index)
        app.downloads.playAhead(order.map { it.track }.filterNot { FamilyVoices.isFamily(it.track) }, baseUrl)
    }

    /**
     * The voice or length changed while a set is loaded: take the playlist rebuilt with the new choices. The bani
     * playing carries on in its new recording from the same line. When it has no recording at the new length, stop.
     */
    fun replacePlaylist(newItems: List<Item>) {
        val now = now ?: return
        if (newItems == items) return
        val i = newItems.indexOfFirst { it.baniId == now.baniId }
        if (i < 0) return stop()
        val wasPlaying = isPlaying
        val oldNext = items.getOrNull(index + 1)?.track?.track
        saveNow()
        items = newItems
        index = i
        fillEntries(index)
        if (newItems[i].track.track == now.track.track) {
            // The same recording: change only the one waiting behind it.
            if (newItems.getOrNull(i + 1)?.track?.track != oldNext && problem == null) {
                if (exo.mediaItemCount > 1) exo.removeMediaItem(1)
                mediaItem(i + 1)?.let(exo::addMediaItem)
            }
        } else {
            startsOver = false          // a new voice chosen after the set ended: Play is to hear it
            val startAt = places.bani(now.baniId)?.let { PlaybackLogic.resumeTime(it, items[i].track.track, items[i].entries) } ?: 0.0
            if (!makeItems(startAt)) return
            if (wasPlaying) play()
        }
        if (wasPlaying) downloadAhead() else downloadsDue = true
        sessionPlayer.refresh()
    }

    /** A recording of the listener's own, loaded before its timing was done, has its timings now: its lines light without loading it again. */
    fun takeTimings(tracks: List<AudioTrack>, timings: (Int) -> List<TimingEntry>) {
        items.forEachIndexed { i, item ->
            if (item.entries.isNotEmpty() || !FamilyVoices.isFamily(item.track.track)) return@forEachIndexed
            val entries = timings(item.track.track)
            if (entries.isEmpty()) return@forEachIndexed
            replaceItem(i, item.copy(track = tracks.firstOrNull { it.track == item.track.track } ?: item.track, entries = entries))
            if (i == index) moveClock(time)
        }
    }

    /** Stop treating what plays as the Sehaj Paath, leaving its place where it is. */
    fun leaveSehaj() {
        if (!isSehaj) return
        saveNow()
        isSehaj = false
    }

    /** Unload what's playing, keeping its saved place. */
    fun stop() {
        pause()
        exo.stop()
        exo.clearMediaItems()
        items = emptyList()
        index = 0
        startsOver = false
        setKey = null
        setName = null
        problem = null
        isSehaj = false
        bookTitle = null
        timingLoader = null
        moveClock(0.0)
    }

    /** Move to another bani in the playlist and start it from the top. */
    private fun jump(to: Int, seconds: Double = 0.0) {
        if (to !in items.indices || to == index) return
        saveNow()
        val wasPlaying = isPlaying
        index = to
        finished = false
        startsOver = false
        jumps += 1
        restartStallTimer()
        downloadsDue = true
        if (!makeItems(seconds)) return
        if (wasPlaying) {
            downloadAhead()
            play()
        } else saveNow()
    }

    fun play() {
        if (now == null) return
        if (startsOver) {
            startsOver = false
            index = 0
            jumps += 1                  // the screen goes to the first bani or page, even with Follow off
            restartStallTimer()
            if (!makeItems(0.0)) return
            downloadsDue = true
        }
        if ((problem != null || exo.playbackState == Player.STATE_IDLE) && !makeItems(time)) return
        finished = false
        if (downloadsDue) downloadAhead()
        connect()
        exo.play()
        isPlaying = true
        startClock()
    }

    /** Something was chosen after a set or book ended: Play stays with what's loaded instead of starting it again. */
    fun keepPlace() { startsOver = false }

    fun pause() {
        exo.pause()
        isPlaying = false
        saveNow()
    }

    fun toggle() = if (isPlaying) pause() else play()

    fun skip(seconds: Double) = seek(time + seconds)

    /** Next line; at a bani's last line in a set, the next bani. */
    fun nextLine() {
        val start = PlaybackLogic.nextLineStart(time, entries)
        if (start != null) seek(start) else if (hasNextBani) jump(index + 1)
    }

    /** Back to the start of this line, or the line before; at a bani's first line in a set, the bani before. */
    fun previousLine() {
        val start = PlaybackLogic.previousLineStart(time, entries)
        if (start != null) seek(start)
        else if (hasPreviousBani) {
            // In a book, the previous recording's last lit line, not the start of what may be an hour-long part.
            if (isBook) {
                fillEntries(index - 1)
                jump(index - 1, items[index - 1].entries.lastOrNull { it.passed }?.start ?: 0.0)
            } else jump(index - 1)
        } else seek(0.0)
    }

    /** Next and Previous on headphones and in the car: between a set's banis. Nothing in a book, nor while held. */
    val canSkipBani get() = !isBook && !isHeld
    fun nextBani() { if (hasNextBani && canSkipBani) jump(index + 1) }
    fun previousBani() { if (hasPreviousBani && canSkipBani) jump(index - 1) }

    /**
     * Add a family voice or a lesson is open over a bani. A set's screen stays on that bani until it closes: moving on
     * would close it, and a recording that can't be made again would go with it.
     */
    var isHeld by mutableStateOf(false); private set
    private val holders = mutableSetOf<Any>()
    fun hold(on: Boolean, by: Any) {
        if (on) holders += by else holders -= by
        isHeld = holders.isNotEmpty()
        sessionPlayer.refresh()
    }

    fun seek(seconds: Double) {
        startsOver = false
        val target = maxOf(0.0, if (duration > 0) minOf(seconds, duration) else seconds)
        exo.seekTo((target * 1000).toLong())
        moveClock(target)
    }

    /** Play from a row of the bani, or the next row the recording times. False when nothing from there on is timed. */
    fun playRow(row: Int): Boolean {
        val start = PlaybackLogic.startTime(row, entries) ?: return false
        seek(start)
        if (!isPlaying) play()
        return true
    }

    fun changeSpeed(value: Float) {
        speed = value
        prefs.edit().putFloat("playbackSpeed", value).apply()
        exo.playbackParameters = PlaybackParameters(value)
    }

    /** Save the place now (also called when the app goes to the background). */
    fun saveNow() {
        val now = now ?: return
        if (finished || isShabadRecording) return
        // Before a book recording's first line, keep its first line, so the place always says where in the book it is.
        val entry = currentEntry?.let(entries::getOrNull) ?: if (isBook) entries.firstOrNull() else null
        val place = Place(track = now.track.track, seconds = time, lineId = entry?.lineId, row = entry?.row)
        if (!isBook) {
            places.saveBani(now.baniId, place)
            lastBani = now.baniId
        }
        setKey?.let { key ->
            val setPlace = SetPlace(index, now.baniId, place)
            places.saveSet(key, setPlace)
            if (isSehaj) places.saveSet(PlaybackLogic.sehajKeyOfBook(key), setPlace)
        }
        places.markLastSet(setKey)
        lastSaved = System.currentTimeMillis()
        lastSet = setKey
    }

    private fun moveClock(seconds: Double) {
        time = seconds
        val entries = entries
        currentEntry = PlaybackLogic.entryIndex(seconds, entries)
        val entry = currentEntry?.let(entries::getOrNull)
        litRow = PlaybackLogic.litRow(seconds, entries)
        litLineId = entry?.takeIf { it.passed }?.lineId
        litWord = entry?.let { e -> PlaybackLogic.wordIndex(seconds, e)?.let { LitWord(it, e.wordStarts.size) } }
        playingRow = entry?.row
        playingLineId = entry?.lineId
        if (isBook) {
            val title = (entry ?: entries.firstOrNull())?.let { app.recordings.pageTitle(it.lineId) }
            if (title != null && title != bookTitle) {
                bookTitle = title
                refreshMetadata()
            }
        }
    }

    // Watching the player

    private fun startClock() {
        clock?.cancel()
        clock = app.scope.launch {
            while (isPlaying) {
                tick()
                delay(100)
            }
        }
    }

    private fun tick() {
        // Only the clock of our own recording: not after its end or a failure.
        if (now == null || finished || problem != null || exo.currentMediaItemIndex != 0) return
        moveClock(exo.currentPosition / 1000.0)
        if (System.currentTimeMillis() - lastSaved >= 5000) saveNow()
    }

    private fun updateWaiting() {
        val waiting = exo.playWhenReady && exo.playbackState == Player.STATE_BUFFERING
        if (waiting == isWaiting) return
        isWaiting = waiting
        restartStallTimer()
    }

    /** A new recording starts its 15 seconds afresh, even if the player was already waiting. */
    private fun restartStallTimer() {
        stalled = false
        stallTimer?.cancel()
        if (!isWaiting) return
        stallTimer = app.scope.launch {
            delay(15_000)
            if (isWaiting) stalled = true
        }
    }

    private inner class Listener : Player.Listener {
        override fun onPlaybackStateChanged(state: Int) {
            if (state == Player.STATE_READY && exo.duration > 0) duration = exo.duration / 1000.0
            updateWaiting()
            if (state == Player.STATE_ENDED && now != null && !finished) reachedEnd()
        }

        override fun onPlayWhenReadyChanged(playWhenReady: Boolean, reason: Int) = followPlayer()
        override fun onPlaybackSuppressionReasonChanged(reason: Int) = followPlayer()

        override fun onMediaItemTransition(item: MediaItem?, reason: Int) {
            if (reason == Player.MEDIA_ITEM_TRANSITION_REASON_AUTO && exo.currentMediaItemIndex == 1) movedOn()
        }

        override fun onPlayerError(error: PlaybackException) = streamFailed()
    }

    /** A call, another app's sound or unplugged headphones stopped it, or the call ended. The bar says so. */
    private fun followPlayer() {
        val playing = exo.playWhenReady && exo.playbackSuppressionReason == Player.PLAYBACK_SUPPRESSION_REASON_NONE
        updateWaiting()
        if (playing == isPlaying) return
        isPlaying = playing
        if (playing) startClock() else saveNow()
    }

    /** The recording couldn't load or the connection dropped. Play tries again. */
    private fun streamFailed() {
        exo.pause()
        isPlaying = false
        problem = app.strings.text("The recording couldn't play. Check your internet connection. Then tap Play to try again.")
        saveNow()
    }

    /** A recording ended and the player is already on the next one: catch up with it. */
    private fun movedOn() {
        now?.let { if (!isBook) places.clearBani(it.baniId) }       // a finished bani starts from the top next time
        index += 1
        fillEntries(index)
        val streaming = exo.currentMediaItem?.localConfiguration?.uri?.scheme != "file"
        if (streaming && app.downloads.localFile(items[index].track) != null) {
            // Its file has landed since it was queued: play that, so it plays offline.
            makeItems(0.0)
        } else {
            exo.removeMediaItem(0)
            mediaItem(index + 1)?.let(exo::addMediaItem)
            duration = if (exo.duration > 0) exo.duration / 1000.0 else items[index].track.duration ?: 0.0
            moveClock(0.0)
            if (isBook) refreshMetadata()               // the ang, also when it's the same one
        }
        saveNow()
        downloadAhead()
        sessionPlayer.refresh()
    }

    private fun reachedEnd() {
        now?.let { if (!isBook && !isShabadRecording) places.clearBani(it.baniId) }
        finished = true
        exo.pause()
        isPlaying = false
        startsOver = items.size > 1
        setKey?.let { key ->
            places.clearSet(key)
            if (isSehaj) places.clearSet(PlaybackLogic.sehajKeyOfBook(key))      // the whole book read
        }
        lastBani = places.lastBani
        lastSet = places.lastSet
        exo.seekTo(0)
        moveClock(0.0)
    }

    // The service

    /** Starts PlaybackService and keeps it while something plays. Media3 wants a controller for that. */
    private fun connect() {
        if (controller != null) return
        controller = MediaController.Builder(app, SessionToken(app, ComponentName(app, PlaybackService::class.java)))
            .setListener(object : MediaController.Listener {
                // Android ended the service, as it may after a long pause: the next Play starts it again.
                override fun onDisconnected(ended: MediaController) { controller = null }
            }).buildAsync()
    }

    /** The app was swiped away: save the place, stop, and let the service go. */
    fun close() {
        pause()
        controller?.let(MediaController::releaseFuture)
        controller = null
    }
}
