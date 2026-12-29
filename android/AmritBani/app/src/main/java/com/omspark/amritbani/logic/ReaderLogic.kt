package com.omspark.amritbani.logic

import com.omspark.amritbani.data.BaniLine
import com.omspark.amritbani.data.DasamComposition
import com.omspark.amritbani.data.Line
import com.omspark.amritbani.data.Raag
import com.omspark.amritbani.data.Visraam

/**
 * The reader's rules in plain Kotlin, ported from iOS's ReaderLogic.swift, so the unit tests can run them. The screens
 * call these. Change them together with the Swift.
 */
object ReaderLogic {
    // Tradition length

    /** The lines of a bani recited at one tradition length (a TraditionLength's place in its list). */
    fun lines(lines: List<BaniLine>, atLength: Int): List<BaniLine> = lines.filter { it.id != null && it.isAt(atLength) }

    private fun BaniLine.isAt(length: Int) = len.getOrNull(length) == 1

    /**
     * Whether a bani's text changes with the tradition length. True for Rehras Sahib, Chaupai Sahib, Kirtan Sohila and
     * Aarti in BaniDB's data.
     */
    fun lengthVaries(lines: List<BaniLine>): Boolean = lines.any { it.len != lines[0].len }

    // Translations

    /** A translation: its language, its translator's key, and its text. */
    data class Translation(val language: String, val key: String, val text: String)

    /**
     * The translation to show under a line: the preferred translator when this line has that one, else the first in the
     * library's order that it has. Null when the line has none in that language.
     */
    fun translation(line: Line, language: String, preferred: String?, order: List<String>): Translation? {
        val options = line.t?.get(language) ?: return null
        val key = (listOfNotNull(preferred) + order + options.keys.sorted()).firstOrNull { !options[it].isNullOrEmpty() }
        return key?.let { Translation(language, it, options.getValue(it)) }
    }

    /**
     * The translation a reader sees: in the chosen language, or in English on a line that has none in it (BaniDB has no
     * Hindi on the Dasam Granth, Jaap Sahib among it). Null when the reader chose none.
     */
    fun shownTranslation(line: Line, language: String, preferred: Map<String, String>, order: (String) -> List<String>): Translation? {
        if (language.isEmpty()) return null
        return listOf(language, "en").distinct().firstNotNullOfOrNull { translation(line, it, preferred[it], order(it)) }
    }

    // Sharing

    /**
     * A line as text, sent with its card: the Gurmukhi, the letters the reader has on under it, the translation with its
     * translator, and where it is.
     */
    fun shareText(line: Line, roman: Boolean, hindi: Boolean, translation: String?, translator: String?, place: String): String =
        buildList {
            add(displayGurmukhi(line.g))
            if (roman && line.r.isNotEmpty()) add(line.r)
            if (hindi && line.h.isNotEmpty()) add(line.h)
            if (translation != null) add("\"${displayGurmukhi(translation)}\"" + (translator?.let { " ($it)" } ?: ""))
            add(place)
        }.joinToString("\n")

    // Words

    /**
     * A line's words as Swift splits them: at each space, except one with a vowel sign or other combining mark right
     * after it. Swift reads that space and mark as one letter, so a BaniDB typo like "ਸ ੁਬ੍ਰਿਤ" stays one word. The word
     * times count words the same way (scripts/word_timings.py, app_words). Empty words go, unless `keepEmpty`.
     */
    fun splitWords(s: String, keepEmpty: Boolean = false): List<String> {
        val words = mutableListOf<String>()
        var start = 0
        for (i in 0..s.length) {
            val ends = i == s.length || (s[i] == ' ' && !(i + 1 < s.length && joinsTheLetterBefore(s[i + 1])))
            if (!ends) continue
            if (i > start || keepEmpty) words.add(s.substring(start, i))
            start = i + 1
        }
        return words
    }

    /** A vowel sign, a nukta or another mark that Swift counts as part of the letter before it, or a zero-width joiner. */
    fun joinsTheLetterBefore(c: Char): Boolean =
        c.category in MARKS || c == '\u200C' || c == '\u200D'

    private val MARKS = setOf(CharCategory.NON_SPACING_MARK, CharCategory.COMBINING_SPACING_MARK, CharCategory.ENCLOSING_MARK)

    // Pause marks

    enum class Pause { MAIN, LIGHT }

    data class Word(val text: String, val pause: Pause?)

    /**
     * The Gurmukhi split into words, each with the pause that follows it. BaniDB gives a word's position from 0 with "v"
     * for a main pause or "y" for a light one.
     */
    fun words(gurmukhi: String, visraam: List<Visraam>?): List<Word> {
        val pauses = visraam.orEmpty().associate { it.position to if (it.kind == "v") Pause.MAIN else Pause.LIGHT }
        return splitWords(gurmukhi).mapIndexed { i, word -> Word(word, pauses[i]) }
    }

    // The word being recited

    enum class Script { GURMUKHI, ROMAN, HINDI }

    /**
     * The spoken words of a line, as indexes into its words: those with a letter in them. Dandas and verse numbers
     * aren't spoken. scripts/word_timings.py counts Gurmukhi and Roman words the same way, and gives word times only
     * when the two counts agree, so the n-th word time is the n-th spoken word in either script. Hindi letters are
     * converted from the Gurmukhi letter by letter, and keep ੴ as it is.
     */
    fun spokenWordIndices(words: List<String>, script: Script): List<Int> =
        words.indices.filter { i -> words[i].any { isLetter(it.code, script) } }

    private fun isLetter(c: Int, script: Script): Boolean = when (script) {
        Script.GURMUKHI -> c in 0x0A05..0x0A39 || c in 0x0A59..0x0A5E || c in 0x0A72..0x0A74
        Script.ROMAN -> c in 0x41..0x5A || c in 0x61..0x7A
        Script.HINDI -> c in 0x0904..0x0939 || c == 0x0950 || c in 0x0958..0x0961 || c in 0x0972..0x097F || c == 0x0A74
    }

    /**
     * Which of a line's words to light for the spoken word `spoken` (counting from 0), or null when this script's words
     * don't line up with the word times (`count` spoken words).
     */
    fun litWordPosition(words: List<String>, script: Script, spoken: Int, count: Int): Int? {
        val indices = spokenWordIndices(words, script)
        return if (indices.size == count) indices.getOrNull(spoken) else null
    }

    // Layout

    /** Pages in each book: Sri Guru Granth Sahib Ji's angs and the Dasam Granth's pages. */
    val pageCount = mapOf("G" to 1430, "D" to 1428)

    /** A new shabad starts here: the reader adds space above it. */
    fun startsShabad(line: Line, after: Line?): Boolean = after != null && line.s != null && line.s != after.s

    /** The Dasam Granth composition that a page belongs to: the last one starting on or before it. */
    fun composition(page: Int, compositions: List<DasamComposition>): DasamComposition? = compositions.lastOrNull { it.page <= page }

    /**
     * The pages a composition covers: from its start to the page before the next one starts (or to the end of the book).
     * A composition that starts mid-page shares that page with the one before.
     */
    fun pages(composition: DasamComposition, compositions: List<DasamComposition>): IntRange {
        val i = compositions.indexOf(composition)
        if (i < 0) return composition.page..composition.page
        val last = compositions.getOrNull(i + 1)?.let { it.page - 1 } ?: pageCount.getValue("D")
        return composition.page..maxOf(composition.page, last)
    }

    /** The raag sections an ang belongs to (an ang where one raag ends and the next begins has two). */
    fun raags(ang: Int, raags: List<Raag>): List<Raag> = raags.filter { ang in it.angRange }

    // Rows

    /**
     * A bani's rows, at one tradition length when `atLength` is given. A break goes before a heading, a new shabad or a
     * new paragraph (pauri, verse or stanza). `resolve` turns a line ID into its line. IDs it can't resolve are skipped
     * (the shipped data has none), and so are lines with no Gurmukhi (two in BaniDB).
     */
    fun items(baniLines: List<BaniLine>, atLength: Int? = null, resolve: (Int) -> Line?): List<ReaderItem> {
        val items = mutableListOf<ReaderItem>()
        var previous: Line? = null
        var paragraph: Int? = null
        for ((row, entry) in baniLines.withIndex()) {
            if (atLength != null && !entry.isAt(atLength)) continue
            val line = entry.id?.let(resolve) ?: continue
            if (line.g.isEmpty()) continue
            val heading = (entry.hd ?: 0) > 0
            val newParagraph = previous != null && entry.pg != null && entry.pg != paragraph
            items.add(ReaderItem(items.size, line, heading, heading || newParagraph || startsShabad(line, previous), row))
            previous = line
            paragraph = entry.pg
        }
        return items
    }

    /** One page's rows, with a break wherever a new shabad starts. Lines with no Gurmukhi are skipped. */
    fun items(lines: List<Line>): List<ReaderItem> {
        val shown = lines.filter { it.g.isNotEmpty() }
        return shown.mapIndexed { i, line -> ReaderItem(i, line, heading = false, shabadBreak = startsShabad(line, shown.getOrNull(i - 1))) }
    }

    /** The translator keys a set of lines has in one language, so a picker offers only what's on screen. */
    fun translatorKeys(lines: List<Line>, language: String): Set<String> =
        lines.flatMapTo(HashSet()) { line -> line.t?.get(language).orEmpty().filterValues { it.isNotEmpty() }.keys }

    // Drawing

    /**
     * Gurmukhi as the font draws it. BaniDB keeps the typing order of the old ASCII Gurmukhi fonts on a few hundred
     * lines, and Unicode shaping draws those marks on a dotted circle. The data stays exactly as BaniDB has it. Only the
     * drawing changes, in two steps:
     * 1. A run of bindi, tippi or addak moves after the vowel signs that follow it, and after a following virama and
     *    consonant ("ਗੁਣਂੀ" draws as "ਗੁਣੀਂ", "ਸੱੁਧ" as "ਸੁੱਧ").
     * 2. ੲ or ੳ with a vowel sign is drawn as the vowel letter, as Unicode asks ("ਜਾੲਂੀ" as "ਜਾਈਂ").
     * Spaces and words are never touched, so the pause mark positions still line up.
     */
    fun displayGurmukhi(s: String): String {
        if (s.none { isMark(it) || it == IRI || it == URA }) return s
        val a = StringBuilder(s)
        var i = 0
        while (i < a.length) {
            if (!isMark(a[i])) { i++; continue }
            var j = i + 1
            while (j < a.length && isMark(a[j])) j++
            // Between two vowel signs on one letter ("ਤਾਂੈ", a BaniDB typo), moving it only draws worse.
            if (i > 0 && isVowelSign(a[i - 1]) && j < a.length && isVowelSign(a[j])) { i = j; continue }
            var k = j
            if (k + 1 < a.length && a[k] == VIRAMA && isConsonant(a[k + 1])) k += 2
            while (k < a.length && isVowelSign(a[k])) k++
            if (k > j) {
                a.replace(i, k, a.substring(j, k) + a.substring(i, j))
                i = k
            } else {
                i = j
            }
        }
        val out = StringBuilder()
        for (c in a) {
            val letter = when (out.lastOrNull()) {
                IRI -> IRI_VOWELS[c]
                URA -> URA_VOWELS[c]
                else -> null
            }
            if (letter != null) out.setCharAt(out.length - 1, letter) else out.append(c)
        }
        return out.toString()
    }

    private const val VIRAMA = '\u0A4D'
    private const val IRI = '\u0A72'
    private const val URA = '\u0A73'
    private val IRI_VOWELS = mapOf('\u0A3F' to '\u0A07', '\u0A40' to '\u0A08', '\u0A47' to '\u0A0F')
    private val URA_VOWELS = mapOf('\u0A41' to '\u0A09', '\u0A42' to '\u0A0A', '\u0A4B' to '\u0A13')

    /** Bindi, tippi or addak. */
    private fun isMark(c: Char) = c == '\u0A02' || c == '\u0A70' || c == '\u0A71'
    private fun isVowelSign(c: Char) = c in '\u0A3E'..'\u0A4C' || c == '\u0A51' || c == '\u0A75'
    private fun isConsonant(c: Char) = c in '\u0A15'..'\u0A39' || c in '\u0A59'..'\u0A5E'

    private const val WORD_JOINER = '\u2060'
    private fun isDanda(c: Char) = c == '\u0964' || c == '\u0965'

    /**
     * A space that lets a line break, except before a danda (। or ॥, often with a verse number), which never starts a
     * line in printed Gurbani: there the space is followed by a word joiner (U+2060), which allows no break beside it
     * and keeps the full space (a no-break space draws narrow in Sant Lipi).
     */
    fun space(before: String): String = if (before.isNotEmpty() && isDanda(before[0])) " $WORD_JOINER" else " "

    /**
     * A word with no break inside it: Unicode lets a line break after a danda even mid-word, which split "॥੧॥" on Dukh
     * Bhanjani Sahib. A word joiner goes after a danda that has more of the word after it.
     */
    fun unbroken(word: String): String = buildString {
        for ((i, c) in word.withIndex()) {
            append(c)
            if (isDanda(c) && i + 1 < word.length) append(WORD_JOINER)
        }
    }

    /** The whole line joined that way, for places that draw it as one string. */
    fun keepingDandasAttached(s: String): String = buildString {
        for ((i, word) in splitWords(s, keepEmpty = true).withIndex()) {
            if (i > 0) append(space(before = word))
            append(unbroken(word))
        }
    }
}

/** One row in a reader: a line, whether it's a heading, and whether a new shabad starts there. */
data class ReaderItem(
    /** The row's position in the reader. A bani can repeat a line, so the line ID isn't unique. */
    val id: Int,
    val line: Line,
    val heading: Boolean,
    val shabadBreak: Boolean,
    /**
     * In a bani, the line's place in the bani's full list of lines (all lengths), which is what the timing files point
     * at. Null on a book page.
     */
    val baniRow: Int? = null,
)
