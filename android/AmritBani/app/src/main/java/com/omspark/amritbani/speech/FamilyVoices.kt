package com.omspark.amritbani.speech

import android.content.Context
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.omspark.amritbani.TestLaunch
import com.omspark.amritbani.data.AudioTrack
import com.omspark.amritbani.data.TimingEntry
import com.omspark.amritbani.data.TrackTiming
import com.omspark.amritbani.state.TraditionLength
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * The recordings made or chosen on this phone: family voices reciting banis, and since #804
 * (docs/record-shabad-spec.md) shabads, kirtan included. They're kept in filesDir/Voices with the timing the phone
 * worked out for each, as iOS's FamilyVoiceStore.swift.
 *
 * A bani's recording is one more track in the list the voice choice, sets and Continue read. A shabad's isn't a voice
 * for anything: it plays on a screen of its own, and a shabad can have any number of them. Their numbers and their
 * voices' numbers start at 900001, after every catalog number.
 *
 * A recording is saved the moment it's finished or chosen, before its timing, so nothing can lose it. Until it's timed
 * it plays without the lit line. Numbers are never used twice, so a saved place can't point at someone else.
 *
 * [toM4a] makes the file that's kept from the plain AAC a recorder writes, and gives its length in seconds.
 */
class FamilyVoices(private val root: File, private val toM4a: (File, File) -> Double = AudioFiles::toM4a) {
    constructor(context: Context) : this(File(context.filesDir, "Voices"))

    @Serializable
    data class Recording(
        val track: Int, val voiceId: Int, val name: String,
        /** 0 for a recording of a shabad. */
        val bani: Int,
        val file: String, val duration: Double, val bytes: Long,
        /** Lines that light, of the lines at the length shown when it was timed. */
        val lit: Int = 0, val total: Int = 0,
        /** When it was added, in milliseconds. */
        val added: Long,
        /** True until its timing is done. */
        val pending: Boolean = true,
        /** The shabad it's of. Null for a bani's. */
        val shabad: OfShabad? = null,
        /** It still has the name it was given when it was saved, a date, so it isn't offered as someone's name. */
        val unnamed: Boolean = false,
        /** The part of a shabad's recording that lights, 0 to 1. */
        val litShare: Double? = null,
    ) {
        val isTimed: Boolean get() = !pending && lit > 0
    }

    /** A shabad's book ("G" or "D"), BaniDB's number, and the line recorded from, heard or held, which names it in lists. */
    @Serializable
    data class OfShabad(val source: String, val number: Int, val line: Int)

    @Serializable
    private data class Index(val nextTrack: Int, val nextVoice: Int, val recordings: List<Recording>)

    data class Voice(val id: Int, val name: String)

    private val indexFile = File(root, "voices.json")
    /** The recording being made now, and who and what it is. */
    private val unfinished = File(root, "unfinished.aac")
    private val unfinishedNote = File(root, "unfinished.json")
    private val saving = Mutex()
    private var nextTrack = FIRST_NUMBER
    private var nextVoice = FIRST_NUMBER

    var recordings by mutableStateOf<List<Recording>>(emptyList()); private set

    /**
     * The list was read, or there was none. Until then nothing is written, so a list that can't be read just now isn't
     * replaced by an empty one.
     */
    private var isLoaded = false

    init { load() }

    /** Reads the list, if it hasn't been. Tried again before a recording is saved, and when the app comes back. */
    fun load() {
        if (isLoaded) return
        // The app was closed while 1.1 wrote the list: Android 8 to 10 kept the one before it under this name.
        File(indexFile.path + ".bak").let { if (it.exists()) it.renameTo(indexFile) }
        val text = try {
            if (indexFile.exists()) indexFile.readText() else null
        } catch (e: IOException) {
            Log.w(TAG, "The list of recordings can't be read now", e)
            return
        }
        val index = try {
            text?.let { json.decodeFromString<Index>(it) }
        } catch (e: IllegalArgumentException) {
            Log.w(TAG, "The list of recordings is damaged: kept under another name", e)
            indexFile.renameTo(File(root, "voices-unreadable-${System.currentTimeMillis()}.json"))
            null
        }
        // New numbers start after every recording that's here, whatever the list says.
        val last = root.list().orEmpty().mapNotNull { Regex("(\\d{6,})\\.(?:m4a|json)$").find(it)?.groupValues?.get(1)?.toIntOrNull() }
            .filter { it in FIRST_NUMBER until FIRST_NUMBER + 1_000_000 }.maxOrNull() ?: (FIRST_NUMBER - 1)
        nextTrack = maxOf(index?.nextTrack ?: 0, last + 1)
        nextVoice = index?.nextVoice ?: (last + 1)
        recordings = index?.recordings.orEmpty().filter { File(root, it.file).exists() }
        isLoaded = true
    }

    // A recording under way

    /** Who recites and which bani, or a shabad's recording with the name it's given to begin with. */
    @Serializable
    private data class Note(val name: String, val bani: Int = 0, val title: String = "", val shabad: OfShabad? = null)

    /**
     * The file a recording is made in. What it's of is written down first, so that whatever happens (a call, a full
     * phone, Android closing the app) what was recorded is saved, now or at the next launch. Only [discardUnfinished]
     * throws it away. One left from before is saved first; when it can't be, this throws and nothing new starts.
     */
    suspend fun begin(name: String, bani: Int, title: String): File = begin(Note(name, bani, title))
    suspend fun begin(name: String, shabad: OfShabad): File = begin(Note(name, shabad = shabad))

    private suspend fun begin(note: Note): File = saving.withLock {
        save(replace = false)
        root.mkdirs()
        replaceFile(unfinishedNote, json.encodeToString(note))
        unfinished
    }

    fun discardUnfinished() {
        unfinished.delete()
        unfinishedNote.delete()
    }

    /**
     * Saves the finished recording, or one left from last time. Null when there's none worth keeping. [replace]: the
     * person said it replaces that voice's recording of the bani. Without that word, one left over goes beside it under
     * its own name. Throws when it can't be saved, with everything still in place to try again. Main thread.
     */
    suspend fun saveUnfinished(replace: Boolean): Recording? = saving.withLock { save(replace) }

    private var lookedForCutOff = false

    /**
     * Saves a recording Android cut off by closing the app. Once, at launch: another window of the app opened later must
     * not take the recording being made in the first.
     */
    suspend fun saveCutOff() {
        saving.withLock {
            if (lookedForCutOff) return
            lookedForCutOff = true
            save(replace = false)
        }
    }

    private suspend fun save(replace: Boolean): Recording? {
        if (!unfinished.exists()) return null
        val note = runCatching { json.decodeFromString<Note>(unfinishedNote.readText()) }.getOrNull()
        if (note == null) {
            // What it's of can't be told, so it can't be listed. It's still not thrown away.
            unfinished.renameTo(File(root, "recording-${System.currentTimeMillis()}.aac"))
            return null
        }
        val m4a = File(root, "unfinished.m4a")
        try {
            val duration = withContext(Dispatchers.Default) { runCatching { toM4a(unfinished, m4a) }.getOrElse { if (unfinished.length() < 8000) 0.0 else throw it } }
            val saved = when {
                duration < 1 -> null
                note.shabad != null -> addPending(m4a, note.shabad, note.name, duration)
                replace -> addPending(m4a, note.name, note.bani, note.title, duration)
                else -> addPending(m4a, freeName(note), note.bani, note.title, duration)
            }
            discardUnfinished()
            return saved
        } finally {
            m4a.delete()                                            // gone already when it was saved
        }
    }

    /** The voice's name, or with a number after it when that voice has a recording of the bani. */
    private fun freeName(note: Note): String = generateSequence(1) { it + 1 }.map { if (it == 1) note.name else "${note.name} $it" }
        .first { name -> existingVoice(name)?.let { recording(it.id, note.bani) } == null }

    // What's here

    /** The banis' recordings as tracks, for the one list every voice is in. */
    val tracks: List<AudioTrack> get() = recordings.filter { it.shabad == null }.map(::track)

    /** A recording as the player takes it. A bani's is offered at every length: the timing skips lines that weren't said. */
    fun track(r: Recording) = AudioTrack(
        track = r.track, bani = r.bani, voice = r.name, voiceId = r.voiceId,
        lengths = if (r.shabad == null) TraditionLength.entries.map { it.key } else emptyList(),
        file = r.file, duration = r.duration, bytes = r.bytes, source = "family", passRate = r.lit.toDouble() / maxOf(1, r.total), timed = r.isTimed,
    )

    /** A shabad's recordings, the newest first. */
    fun ofShabad(source: String, number: Int): List<Recording> =
        recordings.filter { it.shabad?.source == source && it.shabad.number == number }.sortedByDescending { it.added }

    /** Each voice once, in the order added. */
    val voices: List<Voice> get() = recordings.filterNot { it.unnamed }.sortedBy { it.added }.distinctBy { it.voiceId }.map { Voice(it.voiceId, it.name) }

    fun recording(track: Int): Recording? = recordings.firstOrNull { it.track == track }
    fun recording(voiceId: Int, bani: Int): Recording? = recordings.firstOrNull { it.voiceId == voiceId && it.bani == bani }
    fun file(track: Int): File? = recording(track)?.let { File(root, it.file) }

    fun timing(track: Int): List<TimingEntry> {
        if (recording(track)?.isTimed != true) return emptyList()
        return runCatching { json.decodeFromString<TrackTiming>(File(root, "$track.json").readText()).entries }.getOrDefault(emptyList())
    }

    /** The voice with this name, any capitals, so "mataji" joins Mataji. */
    fun existingVoice(name: String): Voice? = voices.firstOrNull { it.name.equals(name, ignoreCase = true) }

    // Changing it

    /**
     * Saves a finished or chosen recording of a bani before its timing, under a file name that reads well. One by the
     * same voice of the same bani is replaced (the screen asks first).
     */
    fun addPending(audio: File, typed: String, bani: Int, baniTitle: String, duration: Double): Recording {
        load()
        val existing = existingVoice(typed)
        val name = existing?.name ?: typed
        val voiceId = existing?.id ?: nextVoice
        val replaced = recordings.filter { it.voiceId == voiceId && it.bani == bani }
        return add(audio, Recording(nextTrack, voiceId, name, bani, "${safe(name)}, ${safe(baniTitle)} $nextTrack.m4a", duration, audio.length(),
            added = System.currentTimeMillis()), replaced)
    }

    /**
     * Saves a finished or chosen recording of a shabad under the name it's given to begin with, before anyone types one.
     * Nothing is replaced: a shabad can have any number.
     */
    fun addPending(audio: File, shabad: OfShabad, name: String, duration: Double): Recording {
        load()
        return add(audio, Recording(nextTrack, nextVoice, name, bani = 0, "$nextTrack.m4a", duration, audio.length(),
            added = System.currentTimeMillis(), shabad = shabad, unnamed = true), emptyList())
    }

    /**
     * Moves the sound in and writes the list with it, before anything is deleted. When the list can't be written, on a
     * full phone perhaps, the sound goes back where it came from, so trying again still has it.
     */
    private fun add(audio: File, recording: Recording, replaced: List<Recording>): Recording {
        if (!isLoaded) throw IOException("The list of recordings hasn't been read")      // or it could take an old one's file
        root.mkdirs()
        val target = File(root, recording.file)
        move(audio, target)
        try {
            write(Index(recording.track + 1, maxOf(nextVoice, recording.voiceId + 1), recordings - replaced.toSet() + recording))
        } catch (e: IOException) {
            move(target, audio)
            throw e
        }
        replaced.forEach(::deleteFiles)
        return recording
    }

    /** Keeps a recording's timing: [rows] as the catalog's timing files hold them. Null when it was removed meanwhile. */
    fun saveTiming(track: Int, rows: List<List<Double>>, duration: Double, lit: Int, total: Int, litShare: Double? = null): Recording? {
        val r = recording(track) ?: return null                     // its name may have changed while it was timed
        replaceFile(File(root, "$track.json"), json.encodeToString(TrackTiming(track, r.bani, rows)))
        val timed = r.copy(duration = duration, lit = lit, total = total, litShare = litShare, pending = false)
        write(Index(nextTrack, nextVoice, recordings.map { if (it.track == track) timed else it }))
        return timed
    }

    /**
     * A recording's new name. The same name as another voice makes it that voice's, as when it's added, unless that voice
     * has this bani too: then the two stay apart under one name.
     */
    fun rename(track: Int, typed: String) {
        val r = recording(track) ?: return
        val name = typed.trim()
        if (name.isEmpty() || name == r.name) return
        val others = recordings - r
        val same = voices.firstOrNull { v -> v.name.equals(name, ignoreCase = true) && others.any { it.voiceId == v.id } }
        val taken = same != null && r.shabad == null && others.any { it.voiceId == same.id && it.bani == r.bani }
        val renamed = if (same != null && !taken) r.copy(voiceId = same.id, name = same.name, unnamed = false)
            // A voice of its own when it was sharing one, so the rest keep theirs.
            else r.copy(voiceId = if (others.any { it.voiceId == r.voiceId }) nextVoice else r.voiceId, name = name, unnamed = false)
        try {
            write(Index(nextTrack, maxOf(nextVoice, renamed.voiceId + 1), recordings.map { if (it.track == track) renamed else it }))
        } catch (e: IOException) {
            Log.w(TAG, "The name couldn't be saved", e)
        }
    }

    fun remove(track: Int) {
        val r = recording(track) ?: return
        // On a phone too full to write the list, the file still goes, and a listed one without its file isn't shown.
        runCatching { write(Index(nextTrack, nextVoice, recordings - r)) }.onFailure {
            Log.w(TAG, "The list of recordings couldn't be written", it)
            recordings = recordings - r
        }
        deleteFiles(r)
    }

    private fun deleteFiles(r: Recording) {
        File(root, r.file).delete()
        File(root, "${r.track}.json").delete()
    }

    private fun write(index: Index) {
        if (!isLoaded) throw IOException("The list of recordings hasn't been read")
        if (TestLaunch.failNextSave) {
            TestLaunch.failNextSave = false
            throw IOException("No room, for a test")
        }
        replaceFile(indexFile, json.encodeToString(index))
        nextTrack = index.nextTrack
        nextVoice = index.nextVoice
        recordings = index.recordings
    }

    /** All of it or none of it, whatever happens while it's written. */
    private fun replaceFile(file: File, text: String) {
        val fresh = File(file.path + ".new")
        try {
            FileOutputStream(fresh).use {
                it.write(text.toByteArray())
                it.fd.sync()
            }
            if (!fresh.renameTo(file)) throw IOException("${file.name} can't be replaced")
        } catch (e: IOException) {
            fresh.delete()
            throw e
        }
    }

    /** A rename, or where that can't be done, a copy and then the original goes. */
    private fun move(from: File, to: File) {
        if (from.renameTo(to)) return
        try {
            from.copyTo(to, overwrite = true)
        } catch (e: IOException) {
            to.delete()
            throw e
        }
        from.delete()
    }

    companion object {
        const val FIRST_NUMBER = 900_001
        private const val TAG = "AmritBani"
        private val json = Json { ignoreUnknownKeys = true }
        fun isFamily(track: Int): Boolean = track >= FIRST_NUMBER

        /** A name made safe for a file name. */
        fun safe(s: String): String = s.map { if (it in "/:\\*?\"<>|") '-' else it }.joinToString("").trim()
    }
}
