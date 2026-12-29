package com.omspark.amritbani.logic

import com.omspark.amritbani.data.Line
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** A day's Hukamnama: its date and its lines. Saved as JSON under the iPhone's names. */
@Serializable
data class Hukamnama(
    val year: Int,
    val month: Int,
    val day: Int,
    val lineIds: List<Int>,
    /** BaniDB says whether this is the newest it has; early in Amritsar's morning it may still be yesterday's. */
    val isLatest: Boolean,
) {
    fun isFor(date: LocalDate): Boolean = date.year == year && date.monthValue == month && date.dayOfMonth == day
}

/**
 * When to ask BaniDB for the Hukamnama, how to read its answer, and what the screen may say about an older one: plain
 * Kotlin, ported from iOS's HukamnamaLogic.swift, HukamnamaService.swift and LibraryView.swift. The day is Amritsar's.
 */
object HukamnamaLogic {
    val AMRITSAR: ZoneId = ZoneId.of("Asia/Kolkata")

    fun amritsarDay(time: Instant): LocalDate = time.atZone(AMRITSAR).toLocalDate()

    /** What to say under a Hukamnama that isn't today's. */
    enum class Note {
        /** BaniDB answered today and this is still its newest. */
        NOT_POSTED_YET,

        /** The last try failed. */
        OFFLINE,
    }

    /**
     * Whether to ask now. BaniDB keeps its answer for 30 minutes, so asking again sooner is no use, except when there's
     * nothing to show, when Amritsar's day has changed since the last try, or a minute after a try that failed.
     */
    fun shouldAsk(now: Instant, lastTry: Instant?, lastFailed: Boolean, hasOne: Boolean, hasTodays: Boolean): Boolean {
        if (hasTodays) return false
        if (lastTry == null || !hasOne) return true
        if (amritsarDay(lastTry) != amritsarDay(now)) return true
        return Duration.between(lastTry, now) > Duration.ofMinutes(if (lastFailed) 1 else 30)
    }

    /** Null when it's today's, and while the app hasn't asked yet today: then nothing is known about today's. */
    fun note(isTodays: Boolean, lastFailed: Boolean, lastAnswer: Instant?, now: Instant): Note? = when {
        isTodays -> null
        lastFailed -> Note.OFFLINE
        lastAnswer != null && amritsarDay(lastAnswer) == amritsarDay(now) -> Note.NOT_POSTED_YET
        else -> null
    }

    // BaniDB's answer

    /**
     * The parts of BaniDB's answer AmritBani uses: the date and every verse's line ID, in order. Null when it isn't the
     * answer expected, or has no verses.
     */
    fun parse(answer: String): Hukamnama? {
        val a = runCatching { json.decodeFromString<Answer>(answer) }.getOrNull() ?: return null
        val ids = a.shabads.flatMap { shabad -> shabad.verses.map { it.verseId } }
        if (ids.isEmpty()) return null
        val day = a.date.gregorian
        return Hukamnama(day.year, day.month, day.date, ids, a.isLatest ?: true)
    }

    private val json = Json { ignoreUnknownKeys = true }

    @Serializable private class Answer(val isLatest: Boolean? = null, val date: Day, val shabads: List<Shabad>)
    @Serializable private class Day(val gregorian: Gregorian)
    @Serializable private class Gregorian(val month: Int, val date: Int, val year: Int)
    @Serializable private class Shabad(val verses: List<Verse>)
    @Serializable private class Verse(val verseId: Int)

    // Home's row

    /**
     * The Hukamnama's first line that isn't a heading, among its first six, for Home's row. The first line when they
     * all are. `resolve` turns a line ID into its line.
     */
    fun firstLine(lineIds: List<Int>, resolve: (Int) -> Line?): Line? {
        val lines = lineIds.take(6).mapNotNull(resolve)
        return lines.firstOrNull { !isHeading(it.g) } ?: lines.firstOrNull()
    }

    /**
     * Whether a line is a heading. Book lines carry no heading mark, so it's told by its words: it names the Guru
     * (ਮਹਲਾ, ਮਃ) or the house (ਘਰੁ), starts with ਰਾਗੁ or ਸਲੋਕ, or has three words or fewer.
     */
    fun isHeading(gurmukhi: String): Boolean {
        val words = ReaderLogic.splitWords(gurmukhi)
        if (words.count { w -> w.any { it in '\u0A05'..'\u0A39' } } <= 3) return true
        if (words.any { it == "ਮਹਲਾ" || it == "ਮਃ" || it == "ਘਰੁ" }) return true
        return startsWith(gurmukhi, "ਰਾਗੁ") || startsWith(gurmukhi, "ਸਲੋਕ")
    }

    /** Whole letters with their vowel signs, as Swift compares: ਸਲੋਕੁ does not start with ਸਲੋਕ. */
    private fun startsWith(s: String, start: String): Boolean =
        s.startsWith(start) && !(s.length > start.length && ReaderLogic.joinsTheLetterBefore(s[start.length]))
}
