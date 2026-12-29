package com.omspark.amritbani.logic

import com.omspark.amritbani.logic.SearchLogic.Mode
import com.omspark.amritbani.logic.shared.SearchKeys
import java.io.ByteArrayOutputStream
import java.io.DataOutputStream
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.channels.FileChannel
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.decodeFromStream
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** data/app/search.json, as iOS reads it: each book line's first letters, Roman letters and English translation. */
@Serializable
private class SearchIndex(val ids: IntArray, val fl: List<String>, val r: List<String>, val en: List<String>)

/** iOS's SearchLogicTests, on a few lines from ang 1 and on the files the build makes, then against the Swift's rules. */
class SearchLogicTest {
    /** A search over a few lines, in the same files the build writes (buildSrc, AppData.kt). */
    private fun searchOver(index: SearchIndex): SearchLogic {
        fun file(keys: List<String>): ByteBuffer {
            val out = ByteArrayOutputStream()
            DataOutputStream(out).run {
                val bytes = keys.map { it.toByteArray() }
                writeInt(keys.size)
                bytes.runningFold(0) { at, b -> at + b.size }.forEach(::writeInt)
                bytes.forEach(::write)
            }
            return ByteBuffer.wrap(out.toByteArray())
        }
        val files = mapOf(
            "search-gurmukhi.bin" to file(index.fl.map(SearchKeys::gurmukhi)),
            "search-initials.bin" to file(index.r.map(SearchKeys::initials)),
            "search-roman.bin" to file(index.r.map(SearchKeys::roman)),
            "search-skeleton.bin" to file(index.r.map(SearchKeys::skeleton)),
            "search-english.bin" to file(index.en.mapIndexed { i, s -> if (index.fl[i].isEmpty()) "" else SearchKeys.english(s) }),
        )
        return SearchLogic(files::getValue)
    }

    private val sample = searchOver(SearchIndex(
        ids = intArrayOf(1, 2, 3, 4),
        fl = listOf("ੴਸਨਕਪਨਨਅਮਅਸਗਪ", "ਜ", "ਆਸਜਸ", "ਸਸਨਹਜਸਲਵ"),
        r = listOf("ikoankaar sat naam karataa purakh nirabhau niravair akaal moorat ajoonee saibha(n) gur prasaadh",
            "jap", "aadh sach jugaadh sach", "sochai soch na hovaiee je sochee lakh vaar"),
        en = listOf("one universal creator god. the name is truth.", "chant and meditate:",
            "true in the prime, true in the beginning of ages,", "by thinking, he cannot be reduced to thought"),
    ))

    @Test fun firstLettersInGurmukhiFindAVowelByItsBearer() {
        assertEquals("ਅ finds ਆਦਿ", listOf(2), sample.search("ਅਸਜਸ", Mode.FIRST_LETTERS))
        assertEquals("spaces between letters are fine", listOf(3), sample.search("ਸ ਸ ਨ", Mode.FIRST_LETTERS))
    }

    /** A no-break space, and a space with a vowel sign after it, which Swift reads as one letter. */
    @Test fun everyKindOfSpaceIsDroppedFromFirstLetters() {
        assertEquals(listOf(3), sample.search("ਸ\u00A0ਸ\u00A0ਨ", Mode.FIRST_LETTERS))
        assertEquals(sample.search("ਸਸ", Mode.FIRST_LETTERS), sample.search("ਸਸ ਿ", Mode.FIRST_LETTERS))
    }

    @Test fun firstLettersInRomanLetters() {
        assertEquals("not this order", emptyList<Int>(), sample.search("assj", Mode.FIRST_LETTERS))
        assertEquals(listOf(2), sample.search("asjs", Mode.FIRST_LETTERS))
        assertEquals(listOf(3), sample.search("ssnhj", Mode.FIRST_LETTERS))
    }

    /** BaniDB has two Dasam Granth lines with no Gurmukhi: a result would open a page that doesn't show them. */
    @Test fun aLineWithNoGurmukhiIsntFound() {
        val s = searchOver(SearchIndex(intArrayOf(7, 8), listOf("", "ਜ"), listOf("", "jap"), listOf("the lord is one", "the lord is one")))
        assertEquals(listOf(1), s.search("lord one", Mode.ENGLISH))
        val index = plain.index
        val empty = index.fl.indices.filter { index.fl[it].isEmpty() }
        assertEquals("the two in the built files", 2, empty.size)
        for (i in empty) assertFalse(i in built.search(index.en[i], Mode.ENGLISH, limit = Int.MAX_VALUE))
    }

    @Test fun romanWordsSpelledLoosely() {
        assertEquals(listOf(0), sample.search("gur prasad", Mode.ROMAN))
        assertEquals(listOf(3), sample.search("sochai soch", Mode.ROMAN))
        assertEquals(SearchKeys.roman("prasad"), SearchKeys.roman("prasaadh"))
    }

    @Test fun englishReadsACurlyApostropheAsAStraightOne() {
        val s = searchOver(SearchIndex(intArrayOf(1, 2, 3), listOf("ਅ", "ਅ", "ਅ"), listOf("", "", ""),
            listOf("the lord's name", "another’s wealth", "the lord is in the soul")))
        for (apostrophe in listOf("'", "’")) {
            assertEquals(listOf(0), s.search("lord${apostrophe}s", Mode.ENGLISH))
            assertEquals(listOf(1), s.search("Another${apostrophe}s", Mode.ENGLISH))
        }
    }

    @Test fun englishNeedsEveryWord() {
        assertEquals(listOf(2), sample.search("true ages", Mode.ENGLISH))
        assertEquals(emptyList<Int>(), sample.search("true god", Mode.ENGLISH))
    }

    @Test fun nothingTypedFindsNothing() {
        for (mode in Mode.entries) for (q in listOf("", "  ", "\n")) assertEquals(emptyList<Int>(), built.search(q, mode))
    }

    @Test fun theWholeIndexFindsJapjisOpening() {
        val index = plain.index
        val hits = built.search("ਸਸਨਹਜਸਲਵ", Mode.FIRST_LETTERS)
        assertTrue("Japji's first pauri", hits.any { index.ids[it] == 4 } || hits.any { index.r[it].startsWith("sochai soch") })
        // Common spellings that differ from BaniDB's.
        for (q in listOf("waheguru", "satnam", "ik onkar", "ek onkar", "sukhmani sukh amrit prabh naam", "anand bhaya meri maye",
            "satgur paya", "hukmee hovan aakaar", "vaahiguroo")) assertFalse(q, built.search(q, Mode.ROMAN).isEmpty())
        val anand = built.search("anand bhaya meri maye", Mode.ROMAN).map { index.r[it] }
        assertTrue("Anand Sahib's first line", anand.any { it.startsWith("ana~dh bhiaa meree maae") || it.startsWith("anandh bhiaa meree maae") })
        assertTrue("a run of one letter finds nothing", built.search("zzzzzz", Mode.ROMAN).isEmpty())
        // English finds the default translator's words too: Ang 1, line 5.
        assertFalse(built.search("bathes thousands cleansed", Mode.ENGLISH).isEmpty())
    }

    // Against the Swift's rules

    @Test fun theBuiltFilesHoldTheSameLines() {
        assertArrayEquals("a search's places are places in the line index", plain.index.ids, BuiltData.service.index.ids)
    }

    @Test fun firstLettersFindWhatTheSwiftFinds() = compare(Mode.FIRST_LETTERS, SearchQueries.firstLetters)
    @Test fun romanFindsWhatTheSwiftFinds() = compare(Mode.ROMAN, SearchQueries.roman)
    @Test fun englishFindsWhatTheSwiftFinds() = compare(Mode.ENGLISH, SearchQueries.english)

    private fun compare(mode: Mode, queries: List<String>) {
        for (q in queries) {
            assertEquals("$mode: $q", plain.search(q, mode, 200), built.search(q, mode))
            assertEquals("$mode, every line: $q", plain.search(q, mode, Int.MAX_VALUE), built.search(q, mode, Int.MAX_VALUE))
        }
        val counts = queries.map { built.search(it, mode).size }
        assertTrue("some find nothing, some a few and some the most", 0 in counts && 200 in counts && counts.any { it in 1..199 })
    }

    companion object {
        /** The files the build made, mapped as the app maps them. */
        private val built = SearchLogic { name ->
            RandomAccessFile(File(BuiltData.folder, name), "r").use { it.channel.map(FileChannel.MapMode.READ_ONLY, 0, it.length()) }
        }

        @OptIn(ExperimentalSerializationApi::class)
        private val plain by lazy { PlainSearch(File(BuiltData.source, "search.json").inputStream().buffered().use { Json.decodeFromStream(it) }) }
    }

    /** The Swift's rules written out again, over plain lists in memory. */
    private class PlainSearch(val index: SearchIndex) {
        private val gurmukhi = index.fl.map(::gurmukhiKey)
        private val initials = index.r.map { letters(it).split(' ').joinToString("") { w -> w.take(1) } }
        private val roman = index.r.map(::romanKey)
        private val outlines = index.r.map(::outline)

        private fun straight(s: String) = s.replace(Regex("[‘’]"), "'")

        fun search(query: String, mode: Mode, limit: Int): List<Int> {
            val q = query.trim()
            fun places(keys: List<String>, needle: String) = if (needle.isEmpty()) emptyList() else keys.indices.filter { needle in keys[it] }
            val found = when (mode) {
                Mode.FIRST_LETTERS ->
                    if (Regex("[\u0A00-\u0A7F]").containsMatchIn(q)) places(gurmukhi, gurmukhiKey(q.replace(" ", "")))
                    else places(initials, letters(q).replace(" ", ""))
                Mode.ROMAN -> {
                    val key = romanKey(q)
                    val close = if (key.replace(" ", "").length >= 2) places(roman, key).take(limit) else emptyList()
                    val outline = outline(q)
                    (close + if (outline.length >= 3) places(outlines, outline) else emptyList()).distinct()
                }
                Mode.ENGLISH -> {
                    val words = straight(q.lowercase()).split(Regex("[^\\p{L}']+")).filter { it.isNotEmpty() }
                    if (words.isEmpty()) emptyList()
                    else index.en.indices.filter { i -> index.fl[i].isNotEmpty() && words.all { it in straight(index.en[i]) } }
                }
            }
            return found.take(limit)
        }

        private fun gurmukhiKey(s: String) = s
            .replace(Regex("[ਆਐਔ]"), "ਅ").replace(Regex("[ਇਈਏ]"), "ੲ").replace(Regex("[ਉਊਓ]"), "ੳ")
            .replace('\u0A59', 'ਖ').replace('\u0A5A', 'ਗ').replace('\u0A5B', 'ਜ').replace('\u0A5E', 'ਫ')
            .replace('\u0A33', 'ਲ').replace('\u0A36', 'ਸ').replace("\u0A3C", "")

        private fun letters(s: String) = s.lowercase().replace("(n)", "n").replace("~", "n").replace(Regex("[^a-z ]"), "")

        private fun romanKey(s: String) = letters(s).replace("aa", "a").replace("ee", "i").replace("oo", "u").replace("w", "v")
            .replace(Regex("([bcdgjkpst])(\\1|h)*"), "$1").replace(Regex("([a-z])\\1+"), "$1").trim().replace(Regex(" +"), " ")

        private fun outline(s: String) = s.lowercase().replace("(n)", "").replace("~", "").replace("w", "v")
            .replace(Regex("[^b-df-gj-np-tvxz]"), "").replace(Regex("(.)\\1+"), "$1")
    }
}

/** What people might type, and odd things they might not, for each way of searching. */
object SearchQueries {
    val firstLetters = listOf(
        "ਸਸਨਹਜਸਲਵ", "ਸਸਨਹ", "ਸ", "ਅਸਜਸ", "ਆਸਜਸ", "ਇਕ", "ੲਕ", "ਉ", "ੳ", "ੴਸਨ", "ਸ ਸ ਨ ਹ", "ਖ਼", "ਖ", "ਗ਼ਗ", "ਜ਼", "ਜ਼ਕ", "ਫ਼", "ਸ਼ਸ", "ਲ਼",
        "ਸਤਿ", "ਙ", "ੜ", "ਞ", "ਸs", "॥", "੧", "ਹਹਹਹ",
        "ssnhjslv", "ssnhj", "s", "asjs", "SSNH", "s s n h", "ikon", "gmkp", "zzz", "123", "ssnh!", "(n)", "~", "x", "hhr", "tmpt",
    )
    val roman = listOf(
        "waheguru", "vaahiguroo", "satnam", "sat naam", "ik onkar", "ek onkar", "gur prasad", "gur prasaadh", "sochai soch",
        "sukhmani sukh amrit prabh naam", "anand bhaya meri maye", "satgur paya", "hukmee hovan aakaar", "nanak", "Nanak Naam",
        "har", "ha", "h", "a", "aa", "hari hari", "deh siva", "chaupai", "amrit vela", "tu", "too", "tuu hee", "moolmantar", "ram",
        "raam raam", "prabh  ji", "w", "wah", "sa(n)t", "sa~t", "sant", "zzzzzz", "q", "guru-granth", "bhau bhagat", "khalsa", "!!", "jo tis",
        "mere man", "kirpa", "ddd", "gobind gobind", "ਸਤ",
    )
    val english = listOf(
        "true name", "true ages", "bathes thousands cleansed", "lord", "the", "a", "lord god", "Waheguru", "naam", "guru nanak",
        "lord's", "lord’s", "don't", "'", "''", "o my mind", "true, true", "TRUE NAME", "ocean", "ocean of peace", "sword",
        "death birth", "zebra", "love", "lov", "e", "é", "ṅ", "nanak says", "says nanak", "universal creator god", "one/two", "/", "123", "1",
        "lotus feet", "beloved husband", "peace peace", "servant nanak begs", "crane", "fish water", "fear-less", "“o", "…", "xyz lord", "victory",
    )
}
