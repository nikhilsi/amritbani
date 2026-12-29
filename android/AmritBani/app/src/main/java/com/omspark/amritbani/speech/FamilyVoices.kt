package com.omspark.amritbani.speech

import android.content.Context
import android.util.AtomicFile
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.data.TimingEntry
import com.omspark.amritbani.data.TrackTiming
import com.omspark.amritbani.state.TraditionLength
import java.io.File
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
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
    /** The recording being made now, and who and what it is. */
    private val unfinished = File(root, "unfinished.aac")
    private val unfinishedNote = File(root, "unfinished.json")
    private val saving = Mutex()
    private var nextTrack = FIRST_NUMBER
    private var nextVoice = FIRST_NUMBER

    var recordings by mutableStateOf<List<Recording>>(emptyList()); private set

    init {
        // With no list, or one that can't be read, new numbers start after every recording that's here.
        val last = root.listFiles().orEmpty().mapNotNull { Regex("(\\d{6,})\\.(?:m4a|json)$").find(it.name)?.groupValues?.get(1)?.toIntOrNull() }.maxOrNull()
        if (last != null && last >= FIRST_NUMBER) {
            nextTrack = last + 1
            nextVoice = last + 1
        }
        try {
            if (indexFile.exists() || File(indexFile.path + ".bak").exists()) json.decodeFromString<Index>(read(indexFile)).let {
                nextTrack = it.nextTrack
                nextVoice = it.nextVoice
                recordings = it.recordings.filter { r -> File(root, r.file).exists() }
            }
        } catch (e: Exception) {
            Log.w("AmritBani", "The list of family voices couldn't be read", e)
            indexFile.renameTo(File(root, "voices-unreadable-${System.currentTimeMillis()}.json"))
        }
    }

    // A recording under way

    @Serializable
    private data class Note(val name: String, val bani: Int, val title: String)

    /**
     * The file a recording is made in. Who recites and which bani are written down first, so that whatever happens (a
     * call, a full phone, Android closing the app) what was recorded is saved, now or at the next launch. Only
     * [discardUnfinished] throws it away. One left from before is saved first; when it can't be, this throws and
     * nothing new starts.
     */
    suspend fun begin(name: String, bani: Int, title: String): File = saving.withLock {
        save(replace = false)
        root.mkdirs()
        replaceFile(unfinishedNote, json.encodeToString(Note(name, bani, title)))
        unfinished
    }

    fun discardUnfinished() {
        unfinished.delete()
        unfinishedNote.delete()
    }

    /**
     * Saves the finished recording, or one left from last time, as a voice. Null when there's none worth keeping.
     * [replace]: the person said it replaces that voice's recording of the bani. Without that word, one left over goes
     * beside it under its own name. Throws when it can't be saved, with everything still in place to try again. Main
     * thread.
     */
    suspend fun saveUnfinished(replace: Boolean): Recording? = saving.withLock { save(replace) }

    private suspend fun save(replace: Boolean): Recording? {
        if (!unfinished.exists()) return null
        val note = runCatching { json.decodeFromString<Note>(read(unfinishedNote)) }.getOrNull()
        if (note == null) {
            // Whose it is can't be told, so it can't be a voice. It's still not thrown away.
            unfinished.renameTo(File(root, "recording-${System.currentTimeMillis()}.aac"))
            return null
        }
        val m4a = File(root, "unfinished.m4a")
        val duration = withContext(Dispatchers.Default) { runCatching { AudioFiles.toM4a(unfinished, m4a) }.getOrElse { if (unfinished.length() < 8000) 0.0 else throw it } }
        if (duration < 1) {
            m4a.delete()
            discardUnfinished()
            return null
        }
        val name = if (replace) note.name else generateSequence(1) { it + 1 }.map { if (it == 1) note.name else "${note.name} $it" }
            .first { name -> existingVoice(name)?.let { recording(it.id, note.bani) } == null }
        return addPending(m4a, name, note.bani, note.title, duration).also { discardUnfinished() }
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
        return runCatching { json.decodeFromString<TrackTiming>(read(File(root, "$track.json"))).entries }.getOrDefault(emptyList())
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
        replaceFile(File(root, "$track.json"), json.encodeToString(TrackTiming(track, r.bani, rows)))
        val timed = r.copy(duration = duration, lit = lit, total = total, pending = false)
        write(Index(nextTrack, nextVoice, recordings.map { if (it.track == track) timed else it }))
        return timed
    }

    fun remove(track: Int) {
        val r = recording(track) ?: return
        // On a phone too full to write the list, the file still goes, and a listed one without its file isn't shown.
        runCatching { write(Index(nextTrack, nextVoice, recordings - r)) }.onFailure {
            Log.w("AmritBani", "The list of family voices couldn't be written", it)
            recordings = recordings - r
        }
        deleteFiles(r)
    }

    private fun deleteFiles(r: Recording) {
        File(root, r.file).delete()
        File(root, "${r.track}.json").delete()
    }

    private fun write(index: Index) {
        replaceFile(indexFile, json.encodeToString(index))
        nextTrack = index.nextTrack
        nextVoice = index.nextVoice
        recordings = index.recordings
    }

    /** All of it or none of it, whatever happens while it's written. */
    private fun replaceFile(file: File, text: String) {
        val atomic = AtomicFile(file)
        val out = atomic.startWrite()
        try {
            out.write(text.toByteArray())
            atomic.finishWrite(out)
        } catch (e: IOException) {
            atomic.failWrite(out)
            throw e
        }
    }

    private fun read(file: File): String = String(AtomicFile(file).readFully())

    companion object {
        const val FIRST_NUMBER = 900_001
        private val json = Json { ignoreUnknownKeys = true }
        fun isFamily(track: Int): Boolean = track >= FIRST_NUMBER

        /** A name made safe for a file name. */
        private fun safe(s: String): String = s.map { if (it in "/:\\*?\"<>|") '-' else it }.joinToString("").trim()
    }
}
