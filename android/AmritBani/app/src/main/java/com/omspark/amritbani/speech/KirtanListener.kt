package com.omspark.amritbani.speech

import android.os.SystemClock
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.BuildConfig
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Find by listening, as iOS's KirtanListener.swift: hears kirtan through the microphone and keeps the three most likely
 * shabads. Every 5 seconds, from 10 seconds on, the last 30 seconds go through the model and the search. It stops by
 * itself after 2 minutes. Nothing leaves the phone, and the listener always taps a shabad to open it.
 */
class KirtanListener(private val app: AmritBaniApp) {
    enum class Phase { IDLE, PREPARING, LISTENING, FINISHED, FAILED }

    var phase by mutableStateOf(Phase.IDLE); private set
    /** The three most likely shabads, best first, from the latest look that heard something. */
    var results by mutableStateOf<List<KirtanSearch.Result>>(emptyList()); private set
    /** A look has finished, so an empty list means nothing stood out, not that no look was taken yet. */
    var looked by mutableStateOf(false); private set
    /** Some look in this listen had a likely shabad, so "No shabad stood out" isn't said after one did. */
    var wasLikely by mutableStateOf(false); private set
    /** The first result when it leads the second clearly. */
    val likely: KirtanSearch.Result? get() = results.firstOrNull()?.takeIf { KirtanSearch.lead(results) > KirtanSearch.LIKELY_LEAD }

    private var job: Job? = null
    private var microphone = Microphone(app, ::stop)
    private val focus = SoundFocus(app, ::stop)                 // a call ends the listen

    /** Starts listening. The model must be on the phone, and the microphone allowed. */
    fun start() {
        if (phase == Phase.PREPARING || phase == Phase.LISTENING) return
        val before = job
        phase = Phase.PREPARING
        results = emptyList()
        looked = false
        wasLikely = false
        job = app.scope.launch {
            before?.join()                  // a look still under way when the last listen was stopped
            try {
                listen()
                quiet()
                phase = Phase.FINISHED
            } catch (e: CancellationException) {
                throw e                     // stop() has said so already
            } catch (e: Exception) {
                Log.w("AmritBani", "Listening stopped", e)
                quiet()
                phase = Phase.FAILED
            }
        }
    }

    /** Stops at once: the microphone is off when this returns, though a look under way takes a moment to end. */
    fun stop() {
        quiet()
        job?.cancel()
        if (phase == Phase.PREPARING || phase == Phase.LISTENING) phase = Phase.FINISHED
    }

    /**
     * Record was tapped (#804): the listening ends, and the microphone goes to the recording, still on, with the last 30
     * seconds it heard. Null when the listening had already ended, and the microphone with it. The sound is still this
     * listen's until the recorder takes it, so nothing else starts playing in between.
     */
    fun handOver(): Microphone? {
        val live = microphone.takeIf { phase == Phase.LISTENING }
        if (live != null) microphone = Microphone(app, ::stop)
        job?.cancel()
        phase = Phase.FINISHED
        return live
    }

    private fun quiet() {
        microphone.stop()
        focus.giveBack()
    }

    /** The model and the search are loaded for each listen and let go when it ends. */
    private suspend fun listen() = app.model.use { model ->
        coroutineScope {
            val search = withContext(Dispatchers.Default) { KirtanSearch.load(app.data.openRaw("kirtan.bin")) }
            app.playback.pause()
            if (!focus.take()) throw IllegalStateException("The sound is in use")
            microphone.start()
            phase = Phase.LISTENING
            // Paath started from the lock screen or headphones meanwhile: listening gives way.
            val watch = launch { snapshotFlow { app.playback.isPlaying }.first { it }; stop() }
            val began = SystemClock.elapsedRealtime()
            var elapsed = 0.0
            while (elapsed < LONGEST) {
                delay(STEP_MS)
                elapsed = (SystemClock.elapsedRealtime() - began) / 1000.0
                if (elapsed < FIRST_LOOK) continue
                val found = withContext(Dispatchers.Default) {
                    val words = model.words(microphone.heard.snapshot()).map { it.text }
                    if (BuildConfig.DEBUG) Log.i("AmritBani", "look at ${elapsed.toInt()} s: ${words.take(12).joinToString(" ")}")
                    search.find(KirtanSearch.heardKeys(words))
                }
                looked = true
                // A look that heard nothing (silence, applause) keeps the last results instead of emptying the list.
                if (found.isNotEmpty()) {
                    results = found
                    if (likely != null) wasLikely = true
                }
            }
            watch.cancel()
        }
    }

    private companion object {
        const val STEP_MS = 5000L
        const val FIRST_LOOK = 10.0
        const val LONGEST = 120.0
    }
}
