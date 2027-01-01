package com.omspark.amritbani

import android.media.AudioFocusRequest
import android.media.AudioManager
import android.net.Uri
import com.omspark.amritbani.speech.AudioFiles
import com.omspark.amritbani.speech.AudioReader
import com.omspark.amritbani.speech.FamilyRecorder
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.speech.Microphone
import com.omspark.amritbani.speech.RecordingLevel
import com.omspark.amritbani.speech.RecordingWriter
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin
import kotlin.math.sqrt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Reading, writing and recording sound with the phone's own encoders and decoders. */
class AudioTest : WalkThrough() {
    private val folder = File(app.cacheDir, "audio-test").apply { deleteRecursively(); mkdirs() }

    /** A stereo WAV: silence for a second, then a tone on one side only. */
    private fun wav(seconds: Int, rate: Int): File {
        val frames = seconds * rate
        val out = ByteBuffer.allocate(44 + frames * 4).order(ByteOrder.LITTLE_ENDIAN)
        out.put("RIFF".toByteArray()).putInt(36 + frames * 4).put("WAVEfmt ".toByteArray()).putInt(16).putShort(1).putShort(2)
            .putInt(rate).putInt(rate * 4).putShort(4).putShort(16).put("data".toByteArray()).putInt(frames * 4)
        for (i in 0 until frames) out.putShort(if (i < rate) 0 else (sin(2 * PI * 440 * i / rate) * 20_000).toInt().toShort()).putShort(0)
        return File(folder, "sound.wav").apply { writeBytes(out.array()) }
    }

    private fun rms(x: FloatArray, from: Double, to: Double, rate: Int): Double {
        val part = x.copyOfRange((from * rate).toInt(), (to * rate).toInt())
        return sqrt(part.sumOf { it.toDouble() * it } / part.size)
    }

    @Test fun aChosenRecordingBecomesAnM4aWithItsTimesKept() {
        val target = File(folder, "brought-in.m4a")
        val shares = mutableListOf<Double>()
        AudioFiles.importAudio(app, Uri.fromFile(wav(6, 48_000)), target, shares::add)
        assertEquals(6.0, AudioFiles.duration(target)!!, 0.1)
        assertTrue("about 64 kbps: ${target.length()}", target.length() < 80_000)
        assertTrue(shares.last() > 0.99)
        val sound = AudioReader(target).use { it.all() }
        assertEquals(6.0, sound.size / 16_000.0, 0.15)
        assertTrue("still silent at the start", rms(sound, 0.1, 0.9, 16_000) < 0.005)
        assertEquals("one side of two, mixed", 20_000 / 32_768.0 / 2 / sqrt(2.0), rms(sound, 1.2, 5.5, 16_000), 0.02)
        // A stretch of it, as a lesson takes a line.
        val stretch = AudioReader(target, from = 0.5, to = 1.5).use { it.all() }
        assertEquals(1.0, stretch.size / 16_000.0, 0.02)
        assertTrue(rms(stretch, 0.0, 0.4, 16_000) < 0.01)
        assertTrue(rms(stretch, 0.6, 0.95, 16_000) > 0.1)
    }

    @Test fun aFileThatIsntSoundIsRefusedAndLeavesNothing() {
        val text = File(folder, "note.mp3").apply { writeText("not a recording") }
        val target = File(folder, "out.m4a")
        assertThrows(IOException::class.java) { AudioFiles.importAudio(app, Uri.fromFile(text), target) }
        assertTrue(!target.exists())
    }

    /** Chosen while the phone is full, perhaps: what it came from is never touched, and nothing half made is left. */
    @Test fun aChosenFileThatCantBeOpenedLeavesNothing() {
        val text = File(folder, "note.mp3").apply { writeText("not a recording") }
        val before = app.cacheDir.list()!!.toSet()
        assertNull(runBlocking { AudioFiles.bringIn(app, Uri.fromFile(text)) })
        assertEquals(before, app.cacheDir.list()!!.toSet())
        assertEquals("not a recording", text.readText())
    }

    private fun tone(seconds: Double, loud: Double = 0.02): FloatArray =
        FloatArray((seconds * AudioFiles.RATE).toInt()) { (sin(2 * PI * 440 * it / AudioFiles.RATE) * loud).toFloat() }

    /**
     * What Find by listening had heard and what comes after it are one sound: no gap, no repeat and no jump where they
     * meet. It can be read before it's closed, as after Android closes the app.
     */
    @Test fun aRecordingThatCarriesOnHasNoJoin() {
        val file = File(folder, "carried-on.aac")
        val sound = tone(8.0)
        val heard = sound.copyOf(5 * AudioFiles.RATE)
        val writer = RecordingWriter(file, RecordingLevel(heard, AudioFiles.RATE))
        writer.write(heard)
        for (at in heard.size until sound.size step AudioFiles.RATE / 10) writer.write(sound.copyOfRange(at, at + AudioFiles.RATE / 10))
        assertEquals(8.0, writer.seconds, 0.01)
        Thread.sleep(3000)
        val cutOff = File(folder, "carried-on-cut-off.m4a")
        assertTrue("most of it is in the file already", AudioFiles.toM4a(file.copyTo(File(folder, "copy.aac")), cutOff) > 7)
        writer.close()
        assertTrue(!writer.hasFailed)
        val m4a = File(folder, "carried-on.m4a")
        assertEquals(8.0, AudioFiles.toM4a(file, m4a), 0.15)
        val got = AudioReader(m4a, AudioFiles.RATE).use { it.all() }
        // A tone with a gap, a repeat or a jump in it isn't as loud in every 20 milliseconds.
        val levels = (10 until 380).map { rms(got, it * 0.02, it * 0.02 + 0.02, AudioFiles.RATE) }
        assertTrue("${levels.min()} to ${levels.max()}", levels.max() / levels.min() < 1.1)
        assertEquals("raised to a page recording's level", 0.21 / sqrt(2.0), levels.average(), 0.02)
    }

    /**
     * Find by listening's microphone goes on into a recording, and after a pause the same file goes on. Once with the
     * phone's own microphone, and once with a file in its place, as the walk-throughs have it.
     */
    @Test fun theMicrophoneGoesOnIntoARecording() = goesOn()

    @Test fun aTestSoundGoesOnIntoARecording() {
        val samples = tone(30.0, loud = 0.1)
        val sound = File(folder, "sound.pcm")
        sound.writeBytes(ByteBuffer.allocate(samples.size * 2).order(ByteOrder.LITTLE_ENDIAN).apply { samples.forEach { putShort((it * 32767).toInt().toShort()) } }.array())
        TestLaunch.listenFile = sound.path
        try { goesOn() } finally { TestLaunch.listenFile = null }
    }

    private fun goesOn() {
        assumeTrue("recording is offered only here", app.hasSpeech)
        val microphone = Microphone(app) {}
        microphone.start()
        Thread.sleep(3000)
        assertEquals("the model's copy", 3.0, microphone.heard.snapshot().size / 16_000.0, 0.7)
        val recorder = FamilyRecorder(app)
        runBlocking(Dispatchers.Main) { recorder.take(microphone, app.family.begin("Kirtan", FamilyVoices.OfShabad("G", 1, 1))) }
        val heard = onMain { recorder.elapsed }
        assertEquals("what was heard is in it at once", 3.0, heard, 0.7)
        Thread.sleep(2000)
        onMain { recorder.pause() }
        val paused = onMain { recorder.elapsed }
        assertEquals(heard + 2, paused, 0.7)
        Thread.sleep(1500)
        assertEquals("nothing while it's paused", paused, onMain { recorder.elapsed }, 0.0)
        onMain { recorder.resume() }
        waitFor("it goes on") { recorder.phase == FamilyRecorder.Phase.RECORDING && !recorder.isResuming }
        Thread.sleep(1500)
        onMain { recorder.finish() }
        val saved = runBlocking(Dispatchers.Main) { app.family.saveUnfinished(replace = true) }!!
        assertEquals("the same file all through", recorder.elapsed, saved.duration, 0.2)
        assertTrue(saved.duration > paused + 1)
        onMain { app.family.remove(saved.track) }
    }

    /** A call, or another app, takes the sound: the recording waits, paused, and Resume goes on in the same file. */
    @Test fun anotherAppTakingTheSoundPausesIt() {
        assumeTrue("recording is offered only here", app.hasSpeech)
        val recorder = FamilyRecorder(app)
        begin(recorder, "Mataji")
        Thread.sleep(1500)
        val manager = app.getSystemService(AudioManager::class.java)
        val call = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT).build()
        manager.requestAudioFocus(call)
        waitFor("it's paused") { recorder.phase == FamilyRecorder.Phase.PAUSED }
        val paused = onMain { recorder.elapsed }
        Thread.sleep(1000)
        manager.abandonAudioFocusRequest(call)
        Thread.sleep(1000)
        assertEquals("it doesn't go on by itself", FamilyRecorder.Phase.PAUSED, onMain { recorder.phase })
        onMain { recorder.resume() }
        waitFor("it goes on") { recorder.phase == FamilyRecorder.Phase.RECORDING }
        Thread.sleep(1500)
        onMain { recorder.finish() }
        assertTrue(onMain { recorder.elapsed } > paused + 1)
        onMain { app.family.discardUnfinished() }
    }

    private fun begin(recorder: FamilyRecorder, name: String) =
        runBlocking(Dispatchers.Main) { recorder.start(app.family.begin(name, 2, "Japji Sahib")) }

    @Test fun theRecorderPausesAndItsRecordingIsSaved() {
        assumeTrue("recording is offered only here", app.hasSpeech)
        val voices = app.family
        onMain { voices.recordings.forEach { voices.remove(it.track) } }
        val recorder = FamilyRecorder(app)
        begin(recorder, "Mataji")
        assertEquals(FamilyRecorder.Phase.RECORDING, onMain { recorder.phase })
        Thread.sleep(2000)
        onMain { recorder.pause() }
        Thread.sleep(1500)
        onMain { recorder.resume() }
        Thread.sleep(1500)
        onMain { recorder.finish() }
        val saved = runBlocking(Dispatchers.Main) { voices.saveUnfinished(replace = true) }!!
        assertEquals("the pause isn't in it", 3.5, saved.duration, 0.6)
        assertEquals(saved.duration, AudioFiles.duration(voices.file(saved.track)!!)!!, 0.1)
        assertTrue(abs(recorder.elapsed - saved.duration) < 0.6)

        // Android closed the app in the middle: nothing said Finish, and the next launch finds it. Mataji's recording of
        // this bani stays, since nobody said to replace it.
        begin(recorder, "Mataji")
        Thread.sleep(2500)
        val cutOff = File(app.filesDir, "Voices/unfinished.aac").copyTo(File(folder, "cut-off.aac"), overwrite = true)
        onMain { recorder.finish() }
        cutOff.copyTo(File(app.filesDir, "Voices/unfinished.aac"), overwrite = true)
        val reopened = FamilyVoices(app)
        val found = runBlocking(Dispatchers.Main) { reopened.saveUnfinished(replace = false) }!!
        assertEquals("Mataji 2", found.name)
        assertTrue("${found.duration} s", found.duration > 1.5)
        assertEquals(2, reopened.recordings.size)
        assertNull("saved once", runBlocking(Dispatchers.Main) { reopened.saveUnfinished(replace = false) })

        // Delete is the only thing that throws one away.
        begin(recorder, "Papaji")
        onMain { recorder.finish(); voices.discardUnfinished() }
        assertNull(runBlocking(Dispatchers.Main) { voices.saveUnfinished(replace = false) })

        // One that couldn't be saved is still there when the next one starts, and is saved then.
        begin(recorder, "Papaji")
        Thread.sleep(2000)
        onMain { recorder.finish() }
        begin(recorder, "Dadiji")
        onMain { recorder.finish(); voices.discardUnfinished() }
        assertEquals(1, onMain { voices.recordings.count { it.name == "Papaji" } })
        onMain { reopened.recordings.forEach { reopened.remove(it.track) }; voices.recordings.forEach { voices.remove(it.track) } }
    }

    /** A damaged list isn't written over, and new numbers start after the recordings that are here. */
    @Test fun anUnreadableListIsKeptAside() {
        val root = File(app.filesDir, "Voices").apply { mkdirs() }
        FamilyVoices(app).apply { recordings.forEach { remove(it.track) } }
        File(root, "voices.json").writeText("{ half a li")
        val old = File(root, "Mataji, Japji Sahib 900041.m4a").apply { writeText("x") }
        val voices = FamilyVoices(app)
        val added = voices.addPending(File(folder, "take.m4a").apply { writeText("x") }, "Papaji", 2, "Japji Sahib", 60.0)
        assertEquals(900_042, added.track)
        assertTrue(old.exists())
        val aside = root.listFiles { f -> f.name.startsWith("voices-unreadable-") }!!
        assertEquals("{ half a li", aside.single().readText())
        voices.remove(added.track)
        File(root, "voices.json").delete()
        assertEquals("also with no list at all", 900_042,
            FamilyVoices(app).run { addPending(File(folder, "take.m4a").apply { writeText("x") }, "Papaji", 2, "Japji Sahib", 60.0).also { remove(it.track) }.track })
        old.delete()
        aside.forEach { it.delete() }
    }

    @Test fun aFamilyVoiceIsKeptUnderANewNumberAndReplacesItsOwnOnly() {
        val voices = FamilyVoices(app)
        voices.recordings.forEach { voices.remove(it.track) }
        fun add(name: String, bani: Int) = voices.addPending(File(folder, "take.m4a").apply { writeText("x") }, name, bani, "Japji Sahib", 60.0)
        val first = add("Mataji", 2)
        val again = add("mataji", 2)
        val other = add("Papaji", 2)
        assertEquals("the same voice, any capitals", first.voiceId, again.voiceId)
        assertTrue("numbers are never used twice", again.track > first.track && other.voiceId != first.voiceId)
        assertEquals(listOf(again, other), voices.recordings)
        assertNull("the one it replaced is gone", voices.file(first.track))
        assertTrue(voices.file(again.track)!!.name.startsWith("Mataji, Japji Sahib"))
        voices.saveTiming(again.track, listOf(listOf(1.0, 0.0, 5.0, 0.0, 0.0, 2.5)), 60.0, 1, 1)
        val reopened = FamilyVoices(app)
        assertEquals("kept across launches", voices.recordings, reopened.recordings)
        assertEquals(listOf(0.0, 2.5), reopened.timing(again.track).single().wordStarts)
        voices.recordings.forEach { voices.remove(it.track) }
    }
}
