package com.omspark.amritbani.data

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class StringsTest {
    private val strings = Strings.languages.associateWith { Strings.read(File(System.getProperty("appStrings")!!, "$it.json").inputStream(), it) }
    private val data = DataService { File(System.getProperty("appData")!!, it).inputStream() }

    /** Every text the code asks for, by its English words, is there in all three languages. */
    @Test fun everyTextInTheCodeIsTranslated() {
        val code = File(System.getProperty("repo")!!, "android/AmritBani/app/src/main/java").walk().filter { it.extension == "kt" }
        val literal = Regex("\"((?:[^\"\\\\$]|\\\\.)*)\"")
        // tr("..."), strings.text("..."), and both sides of tr(if (x) "..." else "...").
        val call = Regex("""\b(?:tr|text)\((?:if \([^"]*\) )?"(?:[^"\\]|\\.)*"(?: else "(?:[^"\\]|\\.)*")?""")
        val missing = mutableListOf<String>()
        var asked = 0
        for (file in code) for (m in call.findAll(file.readText())) for (key in literal.findAll(m.value).map { it.groupValues[1] }) {
            if (key.isBlank()) continue
            asked += 1
            val text = key.replace("\\\"", "\"").replace("\\n", "\n")
            for ((language, s) in strings) if (!s.has(text)) missing += "$language: \"$text\" (${file.name})"
        }
        assertTrue("$asked texts found", asked > 40)
        assertEquals("texts without a translation", emptyList<String>(), missing.distinct())
    }

    /** The names in the data that the app shows translated: sets, groups, compositions, reciters and translators. */
    @Test fun everyNameInTheDataIsTranslated() {
        val library = data.library
        val names = library.sets.map { it.name } + library.baniGroups.map { it.name } + library.dasamCompositions.map { it.name } +
            data.audio.tracks.map { it.voice } + data.audio.books.map { it.voice } + library.translators.values.flatten().map { it[1] }
        val missing = names.distinct().flatMap { n -> strings.filter { !it.value.has(n) }.map { "${it.key}: $n" } }
        assertEquals(emptyList<String>(), missing)
    }

    @Test fun placesAreFilledInOrderOrByNumber() {
        assertEquals("Morning · 2 of 5", Strings.fill("%@ · %lld of %lld", arrayOf<Any>("Morning", 2, 5)))
        assertEquals("of 5: Morning", Strings.fill("of %2\$lld: %1\$@", arrayOf<Any>("Morning", 5)))
        assertEquals("40%", Strings.fill("%lld%%", arrayOf<Any>(40)))
    }

    @Test fun pluralsFollowTheNumber() {
        assertEquals("1 bani", strings.getValue("en").text("%lld banis", 1))
        assertEquals("5 banis", strings.getValue("en").text("%lld banis", 5))
        assertTrue(strings.getValue("pa").text("%lld banis", 5).startsWith("5 "))
    }
}
