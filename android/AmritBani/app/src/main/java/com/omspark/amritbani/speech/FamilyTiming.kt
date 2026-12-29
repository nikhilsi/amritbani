package com.omspark.amritbani.speech

import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.logic.ReaderLogic
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** Works out when each line starts in a family recording, one recording at a time, and keeps the result. */
class FamilyTiming(private val app: AmritBaniApp) {
    /** The recording being timed, and the share of it done. */
    var track by mutableStateOf<Int?>(null); private set
    var share by mutableFloatStateOf(0f); private set
    private val turn = Mutex()

    /**
     * Times a saved recording. [shownRows] are the bani's rows at the length on screen, for the count of lines that
     * light; without them the count is over every row. Cancelled, the recording stays, to be timed again.
     */
    suspend fun time(track: Int, shownRows: Set<Int>? = null): FamilyVoices.Recording = turn.withLock {
        val recording = app.family.recording(track) ?: error("The recording is gone")
        if (!recording.pending) return recording
        this.track = track
        share = 0f
        try {
            val file = app.family.file(track)!!
            var rows = emptySet<Int>()
            val result = withContext(Dispatchers.Default) {
                val lines = app.recordings.readerItems(recording.bani, null)!!.items.mapNotNull { item ->
                    val row = item.baniRow ?: return@mapNotNull null
                    FamilyVoiceTimer.Line(item.line.id, row, item.line.r,
                        ReaderLogic.spokenWordIndices(ReaderLogic.splitWords(item.line.g), ReaderLogic.Script.GURMUKHI).size)
                }
                rows = lines.mapTo(HashSet()) { it.row }
                app.model.open().use { model ->
                    AudioReader(file).use { audio -> FamilyVoiceTimer.time(audio, lines, model, { share = it.toFloat() }, { ensureActive() }) }
                }
            }
            val shown = shownRows ?: rows
            val lit = result.rows.count { it[3] == 0.0 && it[4].toInt() in shown }
            return app.family.saveTiming(track, result.rows, result.duration, lit, shown.size) ?: error("The recording was removed")
        } finally {
            this.track = null
        }
    }

    /** At launch: times any recording whose timing was cut off, or that was saved before the model was here. */
    suspend fun timePending() {
        for (r in app.family.recordings.filter { it.pending }) {
            if (app.model.state != KirtanModelStore.State.Ready) return
            try {
                time(r.track)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.w("AmritBani", "Couldn't time ${r.track}", e)
            }
        }
    }
}
