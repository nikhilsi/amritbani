package com.omspark.amritbani.speech

import android.content.SharedPreferences
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * Learn's progress, as iOS's LearnProgress.swift: for each bani, the last line reached and the lines recited right from
 * memory. Learn opens at the line after the last one reached; the Learn button shows Learn, Learning or Learned.
 */
class LearnProgress(private val prefs: SharedPreferences) {
    @Serializable
    data class Entry(val last: Int? = null, val learned: Set<Int> = emptySet())

    enum class Status { NEW, LEARNING, LEARNED }

    private var entries by mutableStateOf(
        prefs.getString(KEY, null)?.let { runCatching { Json.decodeFromString<Map<String, Entry>>(it) }.getOrNull() } ?: emptyMap())

    fun status(bani: Int, rows: List<Int>): Status = status(entries[bani.toString()], rows)
    fun startIndex(bani: Int, rows: List<Int>): Int = startIndex(entries[bani.toString()], rows)
    fun reached(bani: Int, row: Int) = change(bani) { it.copy(last = row) }
    fun learned(bani: Int, row: Int) = change(bani) { it.copy(learned = it.learned + row) }

    private fun change(bani: Int, how: (Entry) -> Entry) {
        val key = bani.toString()
        entries = entries + (key to how(entries[key] ?: Entry()))
        prefs.edit().putString(KEY, Json.encodeToString(entries)).apply()
    }

    companion object {
        private const val KEY = "learnProgress"

        /** The bani's status over the rows a lesson can teach. */
        fun status(e: Entry?, rows: List<Int>): Status = when {
            e == null || (e.last == null && e.learned.isEmpty()) -> Status.NEW
            rows.isNotEmpty() && e.learned.containsAll(rows) -> Status.LEARNED
            else -> Status.LEARNING
        }

        /**
         * Where a lesson opens: the last line recited, again until it's learned, then the one after it. With another
         * voice or length the same row may not be there: the next row after it. After the last line, the first one not
         * yet learned.
         */
        fun startIndex(e: Entry?, rows: List<Int>): Int {
            val last = e?.last ?: return 0
            val i = rows.indexOfFirst { it >= last }
            if (i < 0) return 0
            if (rows[i] != last || last !in e.learned) return i
            if (i + 1 < rows.size) return i + 1
            return maxOf(0, rows.indexOfFirst { it !in e.learned })
        }
    }
}
