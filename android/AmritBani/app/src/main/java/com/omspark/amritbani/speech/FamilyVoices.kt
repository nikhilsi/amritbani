package com.omspark.amritbani.speech

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.data.TimingEntry
import com.omspark.amritbani.data.TrackTiming
import com.omspark.amritbani.state.TraditionLength
import java.io.File
import java.io.IOException
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * Family voices: a family member's own recordings of banis, kept on the phone in filesDir/Voices with the timing the
 * phone worked out for each, as iOS's FamilyVoiceStore.swift. Each is one more track in the list the voice choice,
 * sets and Continue read. Its number and its voice's number start at 900001, after every catalog number.
 *
 * A recording is saved the moment it's finished or chosen, before its timing, so nothing can lose it. Until it's timed
 * it plays without the lit line. Numbers are never used twice, so a saved place can't point at someone else.
 */
class FamilyVoices(context: Context) {
    @Serializable
    data class Recording(
        val track: Int, val voiceId: Int, val name: String, val bani: Int, val file: String, val duration: Double, val bytes: Long,
        /** Lines that light, of the lines at the length shown when it was timed. */
        val lit: Int = 0, val total: Int = 0,
        /** When it was added, in milliseconds. */
        val added: Long,
        /** True until its timing is done. */
        val pending: Boolean = true,
    ) {
        val isTimed: Boolean get() = !pending && lit > 0
    }

    @Serializable
    private data class Index(val nextTrack: Int, val nextVoice: Int, val recordings: List<Recording>)

    data class Voice(val id: Int, val name: String)

    private val root = File(context.filesDir, "Voices")
    private val indexFile = File(root, "voices.json")
    private var nextTrack = FIRST_NUMBER
    private var nextVoice = FIRST_NUMBER

    var recordings by mutableStateOf<List<Recording>>(emptyList()); private set

    init {
        runCatching { Json.decodeFromString<Index>(indexFile.readText()) }.getOrNull()?.let {
            nextTrack = it.nextTrack
            nextVoice = it.nextVoice
            recordings = it.recordings.filter { r -> File(root, r.file).exists() }
        }
    }

    /** The recordings as tracks. They're offered at every length: the timing skips lines that weren't said. */
    val tracks: List<AudioTrack> get() = recordings.map { r ->
        AudioTrack(track = r.track, bani = r.bani, voice = r.name, voiceId = r.voiceId, lengths = TraditionLength.entries.map { it.key },
            file = r.file, duration = r.duration, bytes = r.bytes, source = "family", passRate = r.lit.toDouble() / maxOf(1, r.total), timed = r.isTimed)
    }

    /** Each family voice once, in the order added. */
    val voices: List<Voice> get() = recordings.sortedBy { it.added }.distinctBy { it.voiceId }.map { Voice(it.voiceId, it.name) }

    fun recording(track: Int): Recording? = recordings.firstOrNull { it.track == track }
    fun recording(voiceId: Int, bani: Int): Recording? = recordings.firstOrNull { it.voiceId == voiceId && it.bani == bani }
    fun file(track: Int): File? = recording(track)?.let { File(root, it.file) }

    fun timing(track: Int): List<TimingEntry> {
        if (recording(track)?.isTimed != true) return emptyList()
        return runCatching { Json.decodeFromString<TrackTiming>(File(root, "$track.json").readText()).entries }.getOrDefault(emptyList())
    }

    /** The family voice with this name, any capitals, so "mataji" joins Mataji. */
    fun existingVoice(name: String): Voice? = voices.firstOrNull { it.name.equals(name, ignoreCase = true) }

    /**
     * Saves a finished or chosen recording before its timing, under a file name that reads well when shared. One by the
     * same voice of the same bani is replaced (the screen asks first). The list is written before anything is deleted.
     */
    fun addPending(audio: File, typed: String, bani: Int, baniTitle: String, duration: Double): Recording {
        root.mkdirs()
        val existing = existingVoice(typed)
        val name = existing?.name ?: typed
        val voiceId = existing?.id ?: nextVoice
        val track = nextTrack
        val target = File(root, "${safe(name)}, ${safe(baniTitle)} $track.m4a")
        target.delete()                                             // a stray from an interrupted save
        if (!audio.renameTo(target)) {
            audio.copyTo(target)
            audio.delete()
        }
        val recording = Recording(track, voiceId, name, bani, target.name, duration, target.length(), added = System.currentTimeMillis())
        val replaced = recordings.filter { it.voiceId == voiceId && it.bani == bani }
        val voiceAfter = if (existing == null) voiceId + 1 else nextVoice
        write(Index(track + 1, voiceAfter, recordings - replaced.toSet() + recording))
        replaced.forEach(::deleteFiles)
        return recording
    }

    /** Keeps a recording's timing: [rows] as the catalog's timing files hold them. Null when it was removed meanwhile. */
    fun saveTiming(track: Int, rows: List<List<Double>>, duration: Double, lit: Int, total: Int): Recording? {
        val r = recording(track) ?: return null
        replaceFile(File(root, "$track.json"), Json.encodeToString(TrackTiming(track, r.bani, rows)))
        val timed = r.copy(duration = duration, lit = lit, total = total, pending = false)
        write(Index(nextTrack, nextVoice, recordings.map { if (it.track == track) timed else it }))
        return timed
    }

    fun remove(track: Int) {
        val r = recording(track) ?: return
        write(Index(nextTrack, nextVoice, recordings - r))
        deleteFiles(r)
    }

    private fun deleteFiles(r: Recording) {
        File(root, r.file).delete()
        File(root, "${r.track}.json").delete()
    }

    private fun write(index: Index) {
        replaceFile(indexFile, Json.encodeToString(index))
        nextTrack = index.nextTrack
        nextVoice = index.nextVoice
        recordings = index.recordings
    }

    private fun replaceFile(file: File, text: String) {
        val temporary = File(file.path + ".new")
        temporary.writeText(text)
        if (!temporary.renameTo(file)) throw IOException("${file.name} couldn't be saved")
    }

    companion object {
        const val FIRST_NUMBER = 900_001
        fun isFamily(track: Int): Boolean = track >= FIRST_NUMBER

        /** A name made safe for a file name. */
        private fun safe(s: String): String = s.map { if (it in "/:\\*?\"<>|") '-' else it }.joinToString("").trim()
    }
}
