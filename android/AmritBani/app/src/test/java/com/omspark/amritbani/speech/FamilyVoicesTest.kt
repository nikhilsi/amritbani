package com.omspark.amritbani.speech

import com.omspark.amritbani.TestLaunch
import com.omspark.amritbani.speech.FamilyVoices.OfShabad
import java.io.File
import java.io.IOException
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

/**
 * The listener's own recordings: nothing may lose one (docs/record-shabad-spec.md, and the review of Dec 31, 2026). The
 * sound in these is a few words of text, and it's "10 seconds" long.
 */
class FamilyVoicesTest {
    @get:Rule val folder = TemporaryFolder()
    private val root by lazy { File(folder.root, "Voices").apply { mkdirs() } }
    private val list get() = File(root, "voices.json")
    private val shabad = OfShabad("G", 201, 8655)

    private fun store() = FamilyVoices(root) { aac, m4a -> aac.copyTo(m4a, overwrite = true); 10.0 }
    private fun sound(text: String = "sound") = folder.newFile().apply { writeText(text) }
    private fun FamilyVoices.add(name: String, bani: Int = 2) = addPending(sound(), name, bani, "Japji Sahib", 60.0)
    private fun FamilyVoices.addShabad(name: String = "Kirtan, Dec 31, 2:14 PM") = addPending(sound(), shabad, name, 60.0)
    private fun FamilyVoices.record(words: String, begin: suspend FamilyVoices.() -> File) = runBlocking { begin().writeText(words) }

    /** What 1.1.0 wrote: anything still at its first value is left out, so "pending" is missing until the timing is done. */
    private val from110 = """{"nextTrack":900004,"nextVoice":900003,"recordings":[""" +
        """{"track":900001,"voiceId":900001,"name":"Mataji","bani":2,"file":"Mataji, Japji Sahib 900001.m4a","duration":61.2,"bytes":5,"lit":9,"total":385,"added":1767040000000,"pending":false},""" +
        """{"track":900003,"voiceId":900002,"name":"Papaji","bani":4,"file":"Papaji, Jaap Sahib 900003.m4a","duration":30.0,"bytes":5,"added":1767050000000}]}"""

    private fun leave110() {
        list.writeText(from110)
        File(root, "Mataji, Japji Sahib 900001.m4a").writeText("mata")
        File(root, "Papaji, Jaap Sahib 900003.m4a").writeText("papa")
        File(root, "900001.json").writeText("""{"track":900001,"bani":2,"lines":[[1.0,0.0,5.0,0.0,0.0,2.5]]}""")
    }

    @Test fun aListFrom110LoadsAsItIs() {
        leave110()
        val store = store()
        assertEquals(listOf("Mataji", "Papaji"), store.recordings.map { it.name })
        val (mataji, papaji) = store.recordings
        assertTrue("timed, with its lines", mataji.isTimed && store.timing(900_001).single().wordStarts == listOf(0.0, 2.5))
        assertTrue("still waiting for its timing", papaji.pending)
        assertTrue(store.recordings.all { it.shabad == null && !it.unnamed && it.litShare == null })
        assertEquals(listOf("Mataji", "Papaji"), store.voices.map { it.name })
        assertEquals("as voices for their banis", listOf(2, 4), store.tracks.map { it.bani })
        assertEquals("looking changes nothing", from110, list.readText())

        val added = store.addShabad()
        assertEquals(900_004, added.track)
        assertEquals(900_003, added.voiceId)
        val again = store()
        assertEquals(store.recordings, again.recordings)
        assertEquals("the old ones are as they were", listOf(mataji, papaji), again.recordings.take(2))
        assertEquals("mata", again.file(900_001)!!.readText())
    }

    /** A recording whose file can't be made into an m4a, on a full phone: its sound stays, and the next try saves it. */
    @Test fun aRecordingThatCannotBeConvertedStays() {
        var full = true
        val store = FamilyVoices(root) { aac, m4a -> if (full) throw IOException("No space left"); aac.copyTo(m4a, overwrite = true); 10.0 }
        store.record("x".repeat(9000)) { begin("Kirtan", shabad) }
        assertThrows(IOException::class.java) { runBlocking { store.saveUnfinished(replace = true) } }
        assertEquals(9000, File(root, "unfinished.aac").length())
        assertEquals(emptyList<Any>(), store.recordings)
        full = false
        assertEquals("Kirtan", runBlocking { store.saveUnfinished(replace = true) }!!.name)
        assertFalse(File(root, "unfinished.aac").exists())
    }

    /** Android 8 to 10 kept the list before this way while 1.1.0 wrote a new one. */
    @Test fun aListCutOffWhileItWasWrittenComesBack() {
        leave110()
        list.renameTo(File(root, "voices.json.bak"))
        list.writeText("""{"nextTrack":9000""")
        assertEquals(2, store().recordings.size)
        assertEquals(2, store().recordings.size)
    }

    @Test fun aDamagedListIsKeptUnderAnotherName() {
        leave110()
        list.writeText("{ half a li")
        val store = store()
        assertEquals(emptyList<Any>(), store.recordings)
        assertEquals("numbers go on after the files that are here", 900_004, store.add("Dadiji").track)
        assertEquals("{ half a li", root.listFiles { f -> f.name.startsWith("voices-unreadable-") }!!.single().readText())
        assertEquals("mata", File(root, "Mataji, Japji Sahib 900001.m4a").readText())
        assertEquals("the name it's kept under isn't taken for a number", 900_005, store().add("Papaji").track)
    }

    /** A list that's there but can't be read just now isn't replaced, and nothing is saved over it. */
    @Test fun nothingIsWrittenBeforeTheListWasRead() {
        leave110()
        list.delete()
        list.mkdirs()                                       // reading it fails, and it isn't damaged
        val store = store()
        assertEquals(emptyList<Any>(), store.recordings)
        val chosen = sound("chosen")
        assertThrows(IOException::class.java) { store.addPending(chosen, shabad, "Kirtan", 60.0) }
        assertEquals("the recording is still there to try again", "chosen", chosen.readText())
        // With no list its number would be the first one's, and so would its file.
        assertThrows(IOException::class.java) { store.addPending(chosen, "Mataji", 2, "Japji Sahib", 60.0) }
        assertEquals("mata", File(root, "Mataji, Japji Sahib 900001.m4a").readText())
        store.record("sung") { begin("Kirtan", shabad) }
        assertThrows(IOException::class.java) { runBlocking { store.saveUnfinished(replace = true) } }

        list.delete()
        list.writeText(from110)
        store.load()                                        // the app came back
        assertEquals(2, store.recordings.size)
        assertEquals(900_004, runBlocking { store.saveUnfinished(replace = true) }!!.track)
        assertEquals(3, store.recordings.size)
    }

    @Test fun aSaveThatFailsKeepsTheRecording() {
        val store = store()
        store.add("Mataji")
        val before = list.readText()
        val files = root.list()!!.toSet()

        // One recorded here.
        store.record("sung") { begin("Kirtan, Dec 31, 2:14 PM", shabad) }
        TestLaunch.failNextSave = true
        assertThrows(IOException::class.java) { runBlocking { store.saveUnfinished(replace = true) } }
        assertEquals("nothing half saved", before, list.readText())
        assertEquals(files + setOf("unfinished.aac", "unfinished.json"), root.list()!!.toSet())
        val saved = runBlocking { store.saveUnfinished(replace = true) }!!
        assertEquals("sung", store.file(saved.track)!!.readText())
        assertEquals(shabad, saved.shabad)

        // A chosen one.
        val chosen = sound("chosen")
        TestLaunch.failNextSave = true
        assertThrows(IOException::class.java) { store.addPending(chosen, "mataji", 2, "Japji Sahib", 60.0) }
        assertEquals("chosen", chosen.readText())
        assertEquals("the one it was to replace stays", 1, store.recordings.count { it.bani == 2 })
        assertEquals("chosen", store.file(store.addPending(chosen, "mataji", 2, "Japji Sahib", 60.0).track)!!.readText())
        assertEquals(1, store.recordings.count { it.bani == 2 })
    }

    /** Android closed the app in the middle: at the next launch it's there, under the name it would have had. */
    @Test fun aRecordingCutOffIsSavedAtTheNextLaunch() = runBlocking {
        val store = store()
        store.record("sung") { begin("Kirtan, Dec 31, 2:14 PM", shabad) }
        val next = store()
        next.saveCutOff()
        val saved = next.recordings.single()
        assertEquals("Kirtan, Dec 31, 2:14 PM", saved.name)
        assertEquals(shabad, saved.shabad)
        assertTrue(saved.unnamed && saved.pending && saved.duration == 10.0)
        assertFalse(File(root, "unfinished.aac").exists())

        // A recording being made now isn't taken for one when another window of the app opens.
        next.record("going on") { begin("Mataji", 2, "Japji Sahib") }
        next.saveCutOff()
        assertEquals(1, next.recordings.size)
        assertEquals("going on", File(root, "unfinished.aac").readText())
    }

    /** One left by 1.1.0, whose note knows nothing of shabads. Nobody said it replaces the one that's there. */
    @Test fun aRecordingCutOffIn110IsSaved() = runBlocking {
        leave110()
        File(root, "unfinished.aac").writeText("recited")
        File(root, "unfinished.json").writeText("""{"name":"Mataji","bani":2,"title":"Japji Sahib"}""")
        val store = store()
        store.saveCutOff()
        val saved = store.recordings.last()
        assertEquals(listOf("Mataji", "Papaji", "Mataji 2"), store.recordings.map { it.name })
        assertEquals("recited", store.file(saved.track)!!.readText())
        assertEquals(2, saved.bani)
    }

    /** One that can't be saved is still there when the next begins, and it's saved then, or nothing begins. */
    @Test fun aNewRecordingNeverWritesOverOneLeftOver() {
        val store = store()
        store.record("first") { begin("Kirtan, one", shabad) }
        TestLaunch.failNextSave = true
        assertThrows(IOException::class.java) { store.record("second") { begin("Kirtan, two", shabad) } }
        assertEquals("first", File(root, "unfinished.aac").readText())
        store.record("second") { begin("Kirtan, two", shabad) }
        assertEquals("first", store.file(store.recordings.single().track)!!.readText())
        // Delete is the only thing that throws one away.
        store.discardUnfinished()
        assertNull(runBlocking { store.saveUnfinished(replace = true) })
    }

    @Test fun aShabadCanHaveAnyNumberAndNoneIsAVoice() {
        val store = store()
        val first = store.addShabad()
        val second = store.addShabad()
        assertTrue(first.track != second.track && first.voiceId != second.voiceId)
        assertEquals(setOf(first, second), store.ofShabad("G", 201).toSet())
        assertEquals(emptyList<Any>(), store.ofShabad("D", 201))
        assertEquals("no bani plays them", emptyList<Any>(), store.tracks)
        assertEquals("a date isn't offered as someone's name", emptyList<Any>(), store.voices)
        store.rename(second.track, " Bhai Sarabjit Singh ")
        assertEquals(listOf("Bhai Sarabjit Singh"), store.voices.map { it.name })
        assertEquals("${second.track}.m4a", store.file(second.track)!!.name)
        store.saveTiming(second.track, listOf(listOf(8655.0, 0.0, 5.0, 0.0, 1.0)), 60.0, 1, 9, litShare = 0.9)
        assertEquals(0.9, store().recording(second.track)!!.litShare!!, 0.0)
        store.remove(second.track)
        assertEquals(listOf(first), store().recordings)
        assertFalse(File(root, "${second.track}.m4a").exists() || File(root, "${second.track}.json").exists())
    }

    @Test fun aNewNameKeepsVoicesApartOrJoinsThem() {
        val store = store()
        val mataji = store.add("Mataji", 2)
        val also = store.add("Mataji", 4)
        val papaji = store.add("Papaji", 2)
        assertEquals(mataji.voiceId, also.voiceId)
        fun now(r: FamilyVoices.Recording) = store.recording(r.track)!!

        store.rename(also.track, "Dadiji")
        assertTrue("a voice of its own", now(also).voiceId !in listOf(mataji.voiceId, papaji.voiceId))
        assertEquals("Mataji", now(mataji).name)
        store.rename(also.track, "papaji")
        assertEquals("another's name makes it that voice's", papaji.voiceId to "Papaji", now(also).voiceId to now(also).name)
        store.rename(mataji.track, "Papaji")
        assertEquals("Papaji", now(mataji).name)
        assertTrue("that voice has this bani: two stay two", now(mataji).voiceId != papaji.voiceId)
        store.rename(mataji.track, "  ")
        assertEquals("nothing typed changes nothing", "Papaji", now(mataji).name)
        TestLaunch.failNextSave = true
        store.rename(mataji.track, "Mataji")
        assertEquals("Papaji", now(mataji).name)
        assertEquals(store.recordings, store().recordings)
    }
}
