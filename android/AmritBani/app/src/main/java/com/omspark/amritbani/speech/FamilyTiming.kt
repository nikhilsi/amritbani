package com.omspark.amritbani.speech

import android.util.Log
import androidx.compose.runtime.mutableStateMapOf
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.BuildConfig
import com.omspark.amritbani.logic.ReaderLogic
import java.io.IOException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * Works out when each line starts in a recording, one recording at a time, and keeps the result. It goes on when the
 * screen that asked closes. Cut off by the app closing, it's tried again at the next launch. Main thread.
 */
class FamilyTiming(private val app: AmritBaniApp) {
    /**
     * Recordings being timed or waiting their turn. Asking for one again waits for the same timing, so the screen, the
     * launch and the model's arrival never time one twice.
     */
    private val timings = HashMap<Int, Deferred<FamilyVoices.Recording>>()
    /** The share of each that's done, 0 to 1. */
    val shares = mutableStateMapOf<Int, Float>()
    private val turn = Mutex()

    /** Times a recording just saved, whatever screen is open. One that can't be timed now is tried again later. */
    fun start(track: Int) { ask(track, null) }

    /**
     * Times a saved recording. [shownRows] are the bani's rows at the length on screen, for the count of lines that
     * light; without them the count is over every row.
     */
    suspend fun time(track: Int, shownRows: Set<Int>? = null): FamilyVoices.Recording = ask(track, shownRows).await()

    private fun ask(track: Int, shownRows: Set<Int>?): Deferred<FamilyVoices.Recording> = timings[track] ?: app.scope.async {
        turn.withLock { timeOnce(track, shownRows) }
    }.also { work ->
        timings[track] = work
        work.invokeOnCompletion { error ->
            timings -= track
            shares -= track
            if (error != null) Log.w("AmritBani", "Couldn't time $track", error)
        }
    }

    private suspend fun timeOnce(track: Int, shownRows: Set<Int>?): FamilyVoices.Recording {
        val recording = app.family.recording(track) ?: error("The recording is gone")
        if (!recording.pending) return recording
        check(app.model.state == KirtanModelStore.State.Ready) { "The model isn't here" }
        val began = System.currentTimeMillis()
        val saved = try {
            if (recording.shabad != null) timeShabad(recording, recording.shabad.line) else timeBani(recording, shownRows)
        } catch (e: OutOfMemoryError) {
            throw IOException("Too long for this phone's memory", e)        // not the app's end, again at every launch
        }
        if (BuildConfig.DEBUG && saved != null) Log.i("AmritBani",
            "timed ${saved.duration} s in ${(System.currentTimeMillis() - began) / 1000.0} s: ${saved.lit} of ${saved.total} lines, share ${saved.litShare}")
        return saved ?: error("The recording was removed")
    }

    private suspend fun timeShabad(recording: FamilyVoices.Recording, line: Int): FamilyVoices.Recording? {
        val track = recording.track
        val file = app.family.file(track)!!
        val (lines, result) = withContext(Dispatchers.Default) {
            val lines = app.data.shabad(line)!!.lines.map { FamilyVoiceTimer.ShabadLine(it.id, it.g) }
            app.model.use { model -> lines to AudioReader(file).use { audio -> FamilyVoiceTimer.timeShabad(audio, lines, model, { shares[track] = it.toFloat() }) } }
        }
        val light = result.rows.filter { it[3] == 0.0 }
        val share = light.sumOf { it[2] - it[1] } / maxOf(1.0, result.duration)
        return app.family.saveTiming(track, result.rows, result.duration, light.distinctBy { it[4] }.size, lines.size, share)
    }

    private suspend fun timeBani(recording: FamilyVoices.Recording, shownRows: Set<Int>?): FamilyVoices.Recording? {
        val track = recording.track
        val file = app.family.file(track)!!
        val (lines, result) = withContext(Dispatchers.Default) {
            val lines = app.recordings.readerItems(recording.bani, null)!!.items.mapNotNull { item ->
                val row = item.baniRow ?: return@mapNotNull null
                FamilyVoiceTimer.Line(item.line.id, row, item.line.r,
                    ReaderLogic.spokenWordIndices(ReaderLogic.splitWords(item.line.g), ReaderLogic.Script.GURMUKHI).size)
            }
            app.model.use { model -> lines to AudioReader(file).use { audio -> FamilyVoiceTimer.time(audio, lines, model, { shares[track] = it.toFloat() }) } }
        }
        val shown = shownRows ?: lines.mapTo(HashSet()) { it.row }
        return app.family.saveTiming(track, result.rows, result.duration, result.rows.count { it[3] == 0.0 && it[4].toInt() in shown }, shown.size)
    }

    /** At launch, and when the model arrives: times any recording whose timing was cut off, or that waited for the model. */
    suspend fun timePending() {
        for (r in app.family.recordings.filter { it.pending }) {
            if (app.model.state != KirtanModelStore.State.Ready) return
            try {
                time(r.track)
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                // Said in the log already. The next one may do better.
            }
        }
    }
}
