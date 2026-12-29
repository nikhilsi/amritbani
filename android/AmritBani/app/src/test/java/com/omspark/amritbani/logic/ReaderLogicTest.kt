package com.omspark.amritbani.logic

import com.omspark.amritbani.data.BaniLine
import com.omspark.amritbani.data.DasamComposition
import com.omspark.amritbani.data.Line
import com.omspark.amritbani.data.LineIndex
import com.omspark.amritbani.data.LinePlace
import com.omspark.amritbani.data.Raag
import com.omspark.amritbani.logic.ReaderLogic.Pause
import com.omspark.amritbani.logic.ReaderLogic.Script
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

private fun line(id: Int = 1, g: String = "ਆਦਿ ਸਚੁ ਜੁਗਾਦਿ ਸਚੁ ॥", v: String = "null", s: String = "null", t: String = "null"): Line =
    fromJson("""{"id":$id,"g":"$g","r":"r","h":"h","v":$v,"s":$s,"t":$t}""")

/** The reader's rules on small, hand-made examples. iOS's ReaderLogicTests. */
class ReaderLogicTest {
    // Pause marks

    @Test fun wordsCarryTheirPauses() {
        val l = line(v = """[[1,"v"],[2,"y"]]""")
        val words = ReaderLogic.words(l.g, l.v)
        assertEquals(listOf("ਆਦਿ", "ਸਚੁ", "ਜੁਗਾਦਿ", "ਸਚੁ", "॥"), words.map { it.text })
        assertEquals(listOf(null, Pause.MAIN, Pause.LIGHT, null, null), words.map { it.pause })
    }

    @Test fun pausePositionsGivenAsTextStillCount() {
        // BaniDB sends some positions as "0" rather than 0.
        val l = line(v = """[["1","v"]]""")
        assertEquals(listOf(null, Pause.MAIN, null, null, null), ReaderLogic.words(l.g, l.v).map { it.pause })
    }

    @Test fun wordsWithoutPauseMarks() {
        assertTrue(ReaderLogic.words(line().g, line().v).all { it.pause == null })
    }

    // Translations

    @Test fun translationPrefersTheChosenTranslator() {
        val l = line(t = """{"en":{"bdb":"A","ms":"B"}}""")
        assertEquals("B", ReaderLogic.translation(l, "en", "ms", listOf("bdb", "ms"))?.text)
    }

    @Test fun translationFallsBackInTheLibraryOrder() {
        val l = line(t = """{"pu":{"ms":"M","ss":"S"}}""")
        // The chosen translator (ft) has nothing on this line: the first in order that it has wins.
        assertEquals("ss", ReaderLogic.translation(l, "pu", "ft", listOf("ss", "ft", "ms"))?.key)
        assertEquals("one the library doesn't list, by its key", "ms", ReaderLogic.translation(l, "pu", null, emptyList())?.key)
    }

    @Test fun translationSkipsEmptyTextAndMissingLanguages() {
        val l = line(t = """{"en":{"bdb":"","ms":"B"}}""")
        assertEquals("ms", ReaderLogic.translation(l, "en", "bdb", listOf("bdb", "ms"))?.key)
        assertNull(ReaderLogic.translation(l, "hi", null, emptyList()))
    }

    /** The text sent with a share card has the letters the reader has on, Hindi ones too. */
    @Test fun shareTextHasTheLettersThatAreOn() {
        val line = Line(1, "ਜਪੁ", "jap", "जपु")
        assertEquals("ਜਪੁ\njap\nजपु\n\"Chant\" (A)\nAng 1", ReaderLogic.shareText(line, roman = true, hindi = true, "Chant", "A", "Ang 1"))
        assertEquals("ਜਪੁ\n\"Chant\"\nAng 1", ReaderLogic.shareText(line, roman = false, hindi = false, "Chant", null, "Ang 1"))
        assertEquals("ਜਪੁ\nजपु\nAng 1", ReaderLogic.shareText(line, roman = false, hindi = true, null, null, "Ang 1"))
        assertEquals("ਜਪੁ\nAng 1", ReaderLogic.shareText(line, roman = false, hindi = false, null, null, "Ang 1"))
        val bare = Line(2, "ਜਪੁ", "", "")
        assertEquals("no empty lines", "ਜਪੁ\nAng 1", ReaderLogic.shareText(bare, roman = true, hindi = true, null, null, "Ang 1"))
    }

    @Test fun shownTranslationFallsBackToEnglishLineByLine() {
        fun shown(l: Line, language: String) = ReaderLogic.shownTranslation(l, language, emptyMap()) { emptyList() }
        // No Hindi on this line (as on the Dasam Granth) and an empty Punjabi one: English shows instead.
        val l = line(t = """{"en":{"bdb":"E"},"pu":{"ss":""}}""")
        assertEquals("en", shown(l, "hi")?.language)
        assertEquals("E", shown(l, "pu")?.text)
        assertNull(shown(l, ""))
        // A line with Hindi keeps it.
        assertEquals("H", shown(line(t = """{"en":{"bdb":"E"},"hi":{"ss":"H"}}"""), "hi")?.text)
    }

    // Tradition length

    @Test fun lengthFilterKeepsLinesFlaggedForThatLength() {
        val lines = fromJson<List<BaniLine>>("""[{"id":1,"len":[1,1,1,1]},{"id":2,"len":[0,0,1,1]},{"id":null,"len":[1,1,1,1]},{"id":3,"len":[0,0,0,1]}]""")
        assertEquals(listOf(1), ReaderLogic.lines(lines, 0).map { it.id })
        assertEquals(listOf(1, 2), ReaderLogic.lines(lines, 2).map { it.id })
        assertEquals(listOf(1, 2, 3), ReaderLogic.lines(lines, 3).map { it.id })
        assertTrue(ReaderLogic.lengthVaries(lines))
    }

    @Test fun lengthDoesNotVaryWhenEveryLineIsTheSame() {
        assertFalse(ReaderLogic.lengthVaries(fromJson<List<BaniLine>>("""[{"id":1,"len":[1,1,1,1]},{"id":2,"len":[1,1,1,1]}]""")))
        assertFalse(ReaderLogic.lengthVaries(emptyList()))
    }

    // Rows

    @Test fun pageRowsBreakWhereAShabadStarts() {
        val lines = listOf(line(1, s = "7"), line(2, s = "7"), line(3, s = "8"))
        assertEquals(listOf(false, false, true), ReaderLogic.items(lines).map { it.shabadBreak })
    }

    @Test fun baniRowsMarkHeadingsAndSkipWhatDoesNotResolve() {
        val baniLines = fromJson<List<BaniLine>>("""[{"id":1,"len":[1,1,1,1],"hd":1},{"id":2,"len":[1,1,1,1],"hd":0},{"id":99,"len":[1,1,1,1]}]""")
        val known = mapOf(1 to line(1, s = "5"), 2 to line(2, s = "5"))
        val items = ReaderLogic.items(baniLines) { known[it] }
        assertEquals(listOf(1, 2), items.map { it.line.id })
        assertEquals(listOf(true, false), items.map { it.heading })
        assertEquals(listOf(0, 1), items.map { it.id })
    }

    /** A row at one length keeps its place among the bani's lines at every length: the timings point there. */
    @Test fun baniRowsCountEveryLength() {
        val baniLines = fromJson<List<BaniLine>>("""[{"id":1,"len":[1,1,1,1]},{"id":2,"len":[0,0,0,1]},{"id":3,"len":[1,1,1,1]}]""")
        val items = ReaderLogic.items(baniLines, atLength = 0) { line(it) }
        assertEquals(listOf(0, 2), items.map { it.baniRow })
        assertEquals(listOf(0, 1), items.map { it.id })
    }

    @Test fun baniRowsBreakWhereAParagraphChanges() {
        // Anand Sahib keeps one shabad ID across its pauris: the paragraph number carries the breaks.
        val baniLines = fromJson<List<BaniLine>>("""[{"id":1,"len":[1,1,1,1],"pg":1},{"id":2,"len":[1,1,1,1],"pg":1},{"id":3,"len":[1,1,1,1],"pg":2}]""")
        assertEquals(listOf(false, false, true), ReaderLogic.items(baniLines) { line(it, s = "5") }.map { it.shabadBreak })
    }

    @Test fun linesWithNoGurmukhiAreSkipped() {
        val lines = listOf(line(1, s = "1"), line(2, g = "", s = "1"), line(3, s = "1"))
        assertEquals(listOf(1, 3), ReaderLogic.items(lines).map { it.line.id })
        assertEquals(listOf(0, 1), ReaderLogic.items(lines).map { it.id })
    }

    @Test fun translatorKeysListOnlyWhatTheLinesHave() {
        val lines = listOf(line(1, t = """{"pu":{"ss":"S"}}"""), line(2, t = """{"pu":{"ss":"S","ft":""}}"""))
        assertEquals(setOf("ss"), ReaderLogic.translatorKeys(lines, "pu"))
        assertEquals(emptySet<String>(), ReaderLogic.translatorKeys(lines, "en"))
    }

    @Test fun compositionPagesRunToTheNextStart() {
        val list = fromJson<List<DasamComposition>>("""[{"name":"Jaap Sahib","page":1},{"name":"Akal Ustat","page":11},{"name":"Hikayats","page":1394}]""")
        assertEquals(1..10, ReaderLogic.pages(list[0], list))
        assertEquals(1394..1428, ReaderLogic.pages(list[2], list))
    }

    // Finding things

    @Test fun lineIndexFindsLinesByBinarySearch() {
        val index = LineIndex(intArrayOf(1, 2, 5, 74212), shortArrayOf(1, 1, 2, 1), "GGGD".toByteArray())
        assertEquals(LinePlace("G", 2), index.locate(5))
        assertEquals(LinePlace("D", 1), index.locate(74212))
        assertNull(index.locate(3))
        assertNull(index.locate(0))
    }

    @Test fun dasamPageBelongsToTheLastCompositionStartingOnOrBeforeIt() {
        val list = fromJson<List<DasamComposition>>("""[{"name":"Jaap Sahib","page":1},{"name":"Akal Ustat","page":11},{"name":"Bachitar Natak","page":39}]""")
        assertEquals("Jaap Sahib", ReaderLogic.composition(10, list)?.name)
        assertEquals("Akal Ustat", ReaderLogic.composition(11, list)?.name)
        assertEquals("Bachitar Natak", ReaderLogic.composition(400, list)?.name)
    }

    @Test fun anAngWhereOneRaagEndsHasBoth() {
        val raags = fromJson<List<Raag>>("""[{"id":1,"g":"ਜਪ","e":"Japji Sahib","angs":[1,8]},{"id":2,"g":"ਸੋ ਦਰ","e":"So Dar","angs":[8,10]}]""")
        assertEquals(listOf(1, 2), ReaderLogic.raags(8, raags).map { it.id })
        assertEquals(listOf(2), ReaderLogic.raags(9, raags).map { it.id })
    }
}

/** iOS's GurmukhiDisplayTests. */
class GurmukhiDisplayTest {
    @Test fun aBindiBeforeAVowelSignIsDrawnAfterIt() {
        fun check(typed: String, drawn: String) = assertEquals(drawn, ReaderLogic.displayGurmukhi(typed))
        check("ਗੁਣਂੀ", "ਗੁਣੀਂ")
        check("ਲਿਖਤਂੀ ਕੁਲੁ", "ਲਿਖਤੀਂ ਕੁਲੁ")
        check("ਤੰੂ", "ਤੂੰ")                        // a tippi before dulainkar
        check("ਸੰਗਿ ਨਾਂਮ", "ਸੰਗਿ ਨਾਂਮ")              // already in order: unchanged
        check("japji", "japji")
        // An iri carrier (Ang 386), an addak before a vowel sign (Tav-Prasad Savaiye) and before a virama
        // (Chaupai Sahib ॥੩੮੬॥).
        check("ਜਾੲਂੀ", "ਜਾਈਂ")
        check("ਸੱੁਧ", "ਸੁੱਧ")
        check("ਸਤੱ੍ਰੁਨ", "ਸਤ੍ਰੁੱਨ")
        assertEquals("words untouched", 2, ReaderLogic.splitWords(ReaderLogic.displayGurmukhi("ਸਤੱ੍ਰੁਨ ॥੩੮੬॥")).size)
    }
}

/** iOS's DandaSpacingTests. */
class DandaSpacingTest {
    @Test fun aDandaStaysWithTheWordBeforeIt() {
        assertEquals("ਤਾਰਿਆ ਜੀਉ \u2060॥", ReaderLogic.keepingDandasAttached("ਤਾਰਿਆ ਜੀਉ ॥"))
        assertEquals("ਸਚੁ \u2060॥\u2060੧॥", ReaderLogic.keepingDandasAttached("ਸਚੁ ॥੧॥"))
        assertEquals("every space stays", " ਸਚੁ  ਨਾਮੁ ", ReaderLogic.keepingDandasAttached(" ਸਚੁ  ਨਾਮੁ "))
        assertEquals(" ", ReaderLogic.space(before = "ਨਾਨਕ"))
        assertEquals("no break after the first danda", "॥\u2060੧॥", ReaderLogic.unbroken("॥੧॥"))
        assertEquals("ਨਾਨਕ", ReaderLogic.unbroken("ਨਾਨਕ"))
    }

    // The word being recited

    private fun spoken(s: String, script: Script) = ReaderLogic.spokenWordIndices(ReaderLogic.splitWords(s), script)

    @Test fun spokenWordsSkipDandasAndVerseNumbers() {
        // Japji Sahib's first pauri ends "ਜੇ ਲਾਇ ਰਹਾ ਲਿਵ ਤਾਰ ॥੧॥": the verse mark isn't a word.
        assertEquals((0..8).toList(), spoken("ਚੁਪੈ ਚੁਪ ਨ ਹੋਵਈ ਜੇ ਲਾਇ ਰਹਾ ਲਿਵ ਤਾਰ ॥", Script.GURMUKHI))
        assertEquals(8, spoken("ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ ਜੇ ਸੋਚੀ ਲਖ ਵਾਰ ॥੧॥", Script.GURMUKHI).size)
        assertEquals("ੴ is a word", listOf(0, 1, 2), spoken("ੴ ਸਤਿ ਨਾਮੁ ॥", Script.GURMUKHI))
        assertEquals((0..8).toList(), spoken("chupai chup na hoviee je lai rahaa liv taar ||", Script.ROMAN))
        assertEquals("the Hindi line keeps ੴ", listOf(0, 1, 2), spoken("ੴ सति नामु ॥", Script.HINDI))
        assertEquals(listOf(0), spoken("ma(n)tr ||1||", Script.ROMAN))
    }

    /** A space before a vowel sign (BaniDB's Dasam Granth page 35) joins it to the word, as Swift splits it. */
    @Test fun wordsSplitAsSwiftSplitsThem() {
        assertEquals(listOf("ਨਾਸੇ", "ਸ ੁਬ੍ਰਿਤ", "ਸੁਬਾਸੇ"), ReaderLogic.splitWords("ਨਾਸੇ ਸ ੁਬ੍ਰਿਤ ਸੁਬਾਸੇ"))
        assertEquals("no empty words", listOf("ਸਤਿ", "ਨਾਮੁ"), ReaderLogic.splitWords(" ਸਤਿ  ਨਾਮੁ "))
        assertEquals(emptyList<String>(), ReaderLogic.splitWords(""))
    }

    @Test fun theLitWordFindsItsPlaceInEachScript() {
        val g = ReaderLogic.splitWords("ਸਤਿ ਨਾਮੁ ॥ ਕਰਤਾ")
        assertEquals("past the danda", 3, ReaderLogic.litWordPosition(g, Script.GURMUKHI, spoken = 2, count = 3))
        assertNull("no fourth word", ReaderLogic.litWordPosition(g, Script.GURMUKHI, spoken = 3, count = 3))
        assertNull("words that don't line up with the Gurmukhi light nothing",
            ReaderLogic.litWordPosition(ReaderLogic.splitWords("aasaa mahalaa pehilaa"), Script.ROMAN, spoken = 0, count = 2))
    }
}
