package com.omspark.amritbani.logic

import com.omspark.amritbani.logic.shared.SearchKeys
import java.nio.Buffer
import java.nio.ByteBuffer
import java.text.Normalizer

/**
 * Offline search over every line of both books, ported from iOS's SearchLogic.swift: by the first letter of each word,
 * the usual way in Gurbani apps, in Gurmukhi or Roman letters; by words in Roman letters; or by English words.
 *
 * The build has already prepared every line's keys, one file per way of searching (docs/android-spec.md 3.4). `open`
 * gives one of those files by name ("search-roman.bin"), mapped from the APK, so a search reads it a small piece at a
 * time and never holds it whole. A search takes a moment: call it off the main thread. Safe from any thread.
 */
class SearchLogic(private val open: (String) -> ByteBuffer) {

    /** A way of searching, and the name its choice is saved under. */
    enum class Mode(val key: String) {
        FIRST_LETTERS("firstLetters"), ROMAN("roman"), ENGLISH("english");

        companion object {
            fun of(key: String?): Mode = entries.firstOrNull { it.key == key } ?: FIRST_LETTERS
        }
    }

    private val gurmukhiInitials by lazy { SearchFile(open("search-gurmukhi.bin")) }
    private val romanInitials by lazy { SearchFile(open("search-initials.bin")) }
    private val romanKeys by lazy { SearchFile(open("search-roman.bin")) }
    private val skeletons by lazy { SearchFile(open("search-skeleton.bin")) }
    private val english by lazy { SearchFile(open("search-english.bin")) }

    /** Up to `limit` matching lines, as places in the line index (LineIndex.ids), in book order. */
    fun search(query: String, mode: Mode, limit: Int = LIMIT): List<Int> {
        // An accent typed as a mark of its own joins its letter, as Swift reads the two.
        val q = Normalizer.normalize(query, Normalizer.Form.NFC).trim()
        if (q.isEmpty()) return emptyList()
        return when (mode) {
            Mode.FIRST_LETTERS ->
                if (q.any { it in '\u0A00'..'\u0A7F' }) gurmukhiInitials.find(listOf(SearchKeys.gurmukhi(q.replace(SPACES, ""))), limit)
                else romanInitials.find(listOf(SearchKeys.romanLetters(q).replace(" ", "")), limit)
            Mode.ROMAN -> {
                // Close spellings first, then lines whose loose outline matches (waheguru finds vaahiguroo).
                val key = SearchKeys.roman(q)
                val close = if (key.count { it != ' ' } >= 2) romanKeys.find(listOf(key), limit) else emptyList()
                val outline = SearchKeys.skeleton(q)
                if (outline.length < 3 || close.size >= limit) close
                else close + skeletons.find(listOf(outline), limit - close.size, skip = close.toSet())
            }
            Mode.ENGLISH -> english.find(englishWords(q), limit)
        }
    }

    companion object {
        /** The most lines a search shows. The results say so when they reach it, and those words name the number. */
        const val LIMIT = 200

        /** Any kind of space, with a vowel sign typed right after it: Swift reads those as one, and drops both. */
        private val SPACES = Regex("[\\s\\p{Z}][\\p{M}\\u200C\\u200D]*")

        /** The words of a search in English: runs of letters and '. */
        private fun englishWords(q: String): List<String> {
            val words = mutableListOf(StringBuilder())
            SearchKeys.english(SearchKeys.lower(q)).codePoints().forEach { c ->
                if (Character.isAlphabetic(c) || c == '\''.code) words.last().appendCodePoint(c) else words.add(StringBuilder())
            }
            return words.filter { it.isNotEmpty() }.map { it.toString() }
        }
    }
}

/**
 * One of the build's search files (buildSrc, AppData.kt): the number of lines, where each line's key starts and one more
 * for the end, then the keys as UTF-8, one after another. Numbers are big endian.
 */
private class SearchFile(private val file: ByteBuffer) {
    private val count = file.getInt(0)

    /** The first `limit` lines, in order, whose key holds every one of the words. A line in `skip` is passed over. */
    fun find(words: List<String>, limit: Int, skip: Set<Int> = emptySet()): List<Int> {
        val needles = Array(words.size) { words[it].toByteArray() }
        if (needles.isEmpty() || needles.any { it.isEmpty() }) return emptyList()
        val found = mutableListOf<Int>()
        val starts = IntArray(LINES_AT_ONCE + 1)
        var keys = ByteArray(0)
        // Reading a mapped file one byte at a time is slow on Android, so a few hundred lines are copied at once.
        for (first in 0 until count step LINES_AT_ONCE) {
            val n = minOf(LINES_AT_ONCE, count - first)
            at(4 + 4 * first).asIntBuffer().get(starts, 0, n + 1)
            val from = starts[0]
            val size = starts[n] - from
            if (keys.size < size) keys = ByteArray(size)
            at(4 + 4 * (count + 1) + from).get(keys, 0, size)
            for (i in 0 until n) {
                if (!needles.all { holds(keys, starts[i] - from, starts[i + 1] - from, it) } || first + i in skip) continue
                found.add(first + i)
                if (found.size >= limit) return found
            }
        }
        return found
    }

    /** The file from `position` on. Its own copy of the place, so two searches can read at once. */
    private fun at(position: Int): ByteBuffer {
        val b = file.duplicate()
        // Called on Buffer: ByteBuffer has no position() of its own on Android 8.
        (b as Buffer).position(position)
        return b
    }

    /** Whether the bytes from `from` up to `to` hold the needle. */
    private fun holds(bytes: ByteArray, from: Int, to: Int, needle: ByteArray): Boolean {
        for (start in from..to - needle.size) {
            var i = 0
            while (i < needle.size && bytes[start + i] == needle[i]) i++
            if (i == needle.size) return true
        }
        return false
    }

    private companion object {
        const val LINES_AT_ONCE = 256
    }
}
