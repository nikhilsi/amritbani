package com.omspark.amritbani.speech

import android.net.Uri
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.exoplayer.ExoPlayer
import com.omspark.amritbani.AmritBaniApp
import java.io.File
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * One Learn lesson, as iOS's LearnLesson.swift: line by line, the voice recites the line from its recording, the
 * learner recites it back, and LearnScorer marks each word with the kirtan model's hearing. Then a take from memory; a
 * right one marks the line learned. The paath stays paused while the lesson is open. A call, unplugged headphones or
 * leaving the app ends a take and throws it away.
 */
class LearnLesson(private val app: AmritBaniApp, private val bani: Int, val lines: List<LessonLine>, startIndex: Int, private val recording: File) {
    enum class Phase {
        PREPARING,
        /** Waiting for the learner: listen, then the microphone. */
        READY, PLAYING, RECORDING, SCORING, SCORED, FINISHED, FAILED,
    }

    var phase by mutableStateOf(Phase.PREPARING); private set
    var index by mutableIntStateOf(startIndex.coerceIn(0, maxOf(0, lines.size - 1))); private set
    var memory by mutableStateOf(false); private set
    var score by mutableStateOf<LearnScorer.Score?>(null); private set
    /** The take from memory was right: the line is learned. */
    var learnedNow by mutableStateOf(false); private set
    /** The microphone couldn't start for the last take. */
    var startError by mutableStateOf(false); private set
    val current: LessonLine? get() = lines.getOrNull(index)

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val progress = app.learnProgress
    private var model: KirtanModel? = null
    private var player: ExoPlayer? = null
    private val ring = AudioRing()
    private val microphone = Microphone(app, ring)
    private val focus = SoundFocus(app) { interrupted() }
    private var notChecked: Set<Int> = emptySet()
    /** Not checked for each line, worked out once from the voice's own recitation. */
    private val known = HashMap<Int, Set<Int>>()
    private var arriving: Job? = null
    private var ahead: Job? = null
    private var stopPlaying: Job? = null
    private var stopTake: Job? = null
    private var closed = false

    /** Opens the model and the recording, then the voice recites the first line. */
    fun open() {
        scope.launch {
            app.playback.pause()
            app.playback.keepPlace()        // Play from headphones mustn't move a finished set's screen under the lesson
            try {
                val opened = withContext(Dispatchers.Default) { app.model.open() }
                if (closed) return@launch opened.close()
                model = opened
                player = ExoPlayer.Builder(app)
                    .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_SPEECH).build(), false)
                    .setHandleAudioBecomingNoisy(true).build()
                    .apply { setMediaItem(MediaItem.fromUri(Uri.fromFile(recording))); prepare() }
                focus.take()
                // The paath started from the lock screen or headphones: paused again, and any take is thrown away.
                launch {
                    snapshotFlow { app.playback.isPlaying }.collect { if (it) { app.playback.pause(); focus.take(); interrupted() } }
                }
                arrive()
            } catch (e: Exception) {
                Log.w("AmritBani", "The lesson couldn't open", e)
                if (!closed) phase = Phase.FAILED
            }
        }
    }

    fun close() {
        if (closed) return
        closed = true
        microphone.stop()
        focus.giveBack()
        player?.release()
        player = null
        scope.cancel()
        val open = model
        model = null
        // Off the main thread: it waits for a look under way.
        app.scope.launch(Dispatchers.Default) { open?.close() }
    }

    /** On a new line: work out which words can't be checked, then the voice recites it. */
    private fun arrive() {
        val line = current ?: return
        arriving?.cancel()
        phase = Phase.PREPARING
        clearScore()
        arriving = scope.launch {
            notChecked = notCheckedWords(line)
            phase = Phase.READY
            hear()
            // The next line's, while the voice recites this one, so Next line doesn't wait.
            ahead?.cancel()
            ahead = lines.getOrNull(index + 1)?.let { next -> scope.launch { notCheckedWords(next) } }
        }
    }

    private suspend fun notCheckedWords(line: LessonLine): Set<Int> {
        known[line.row]?.let { return it }
        val model = model ?: return emptySet()
        return withContext(Dispatchers.Default) {
            runCatching {
                val samples = AudioReader(recording, from = line.start, to = line.end).use { it.all() }
                LearnScorer.notChecked(line.words, model.words(samples))
            }.getOrDefault(emptySet())
        }.also { known[line.row] = it }
    }

    private fun clearScore() {
        score = null
        learnedNow = false
        startError = false
    }

    /** The voice recites the line. */
    fun hear() {
        val line = current ?: return
        val player = player ?: return
        if (phase != Phase.READY && phase != Phase.SCORED) return
        val before = phase
        player.seekTo((line.start * 1000).toLong())
        player.play()
        phase = Phase.PLAYING
        stopPlaying?.cancel()
        stopPlaying = scope.launch {
            // By its own clock: a slow start doesn't cut the line short.
            while (player.currentPosition < (line.end + 0.15) * 1000 && player.playWhenReady && player.playbackState != ExoPlayer.STATE_ENDED) delay(30)
            player.pause()
            if (phase == Phase.PLAYING) phase = before
        }
    }

    /** The microphone: starts a take, or ends one and scores it. */
    fun toggleTake() {
        when (phase) {
            Phase.RECORDING -> finishTake()
            Phase.READY, Phase.SCORED, Phase.PLAYING -> startTake()
            else -> {}
        }
    }

    private fun startTake() {
        val line = current ?: return
        stopPlaying?.cancel()
        player?.pause()
        clearScore()
        try {
            focus.take()
            microphone.start()
        } catch (e: Exception) {
            Log.w("AmritBani", "The microphone didn't start", e)
            startError = true
            phase = Phase.READY
            return
        }
        progress.reached(bani, line.row)        // the place counts once the line is recited, not when it's only shown
        phase = Phase.RECORDING
        // It also stops by itself: twice the line's length plus a few seconds.
        stopTake?.cancel()
        stopTake = scope.launch {
            delay((minOf(29.0, 2 * (line.end - line.start) + 3) * 1000).toLong())
            if (phase == Phase.RECORDING) finishTake()
        }
    }

    private fun finishTake() {
        val line = current ?: return
        val model = model ?: return
        stopTake?.cancel()
        microphone.stop()
        val samples = ring.snapshot()
        phase = Phase.SCORING
        val unchecked = notChecked
        val fromMemory = memory
        scope.launch {
            val result = withContext(Dispatchers.Default) {
                val heard = runCatching { model.words(samples) }.getOrDefault(emptyList())
                LearnScorer.score(line.words, heard, unchecked)
            }
            if (phase != Phase.SCORING || current?.row != line.row) return@launch
            score = result
            if (fromMemory && result.tip == LearnScorer.Tip.AllRight) {
                learnedNow = true
                progress.learned(bani, line.row)
            }
            phase = Phase.SCORED
        }
    }

    fun tryAgain() {
        if (phase != Phase.SCORED) return
        clearScore()
        phase = Phase.READY
    }

    fun fromMemory() {
        if (phase != Phase.SCORED && phase != Phase.READY) return
        memory = true
        clearScore()
        phase = Phase.READY
    }

    fun next() {
        if (phase == Phase.PREPARING || phase == Phase.SCORING || phase == Phase.RECORDING) return
        stopPlaying?.cancel()
        player?.pause()
        memory = false
        if (index + 1 >= lines.size) {
            phase = Phase.FINISHED
            return
        }
        index += 1
        arrive()
    }

    /** A call, or the app was left: the take is thrown away and the line waits again. */
    fun interrupted() {
        stopPlaying?.cancel()
        stopTake?.cancel()
        player?.pause()
        if (phase == Phase.RECORDING || phase == Phase.PLAYING) {
            microphone.stop()
            clearScore()
            phase = Phase.READY
        }
    }
}
