package com.omspark.amritbani.logic.shared

/**
 * The keys search compares, ported from iOS's SearchLogic.swift. The build prepares every line's keys with this
 * code (buildSrc, AppData.kt) and the app reads a query with it, so the two always agree. Change it together with
 * the Swift.
 */
object SearchKeys {
    /**
     * First letters as first-letter search reads them: a vowel by its bearer (ਆ ਐ ਔ as ਅ, ਇ ਈ ਏ as ੲ, ਉ ਊ ਓ as ੳ)
     * and a dotted letter by its base (ਖ਼ as ਖ), so ਅ finds ਆਦਿ.
     */
    fun gurmukhi(s: String): String = buildString {
        for (c in s) when (c.code) {
            0x0A06, 0x0A10, 0x0A14 -> append('\u0A05')
            0x0A07, 0x0A08, 0x0A0F -> append('\u0A72')
            0x0A09, 0x0A0A, 0x0A13 -> append('\u0A73')
            0x0A59 -> append('\u0A16')
            0x0A5A -> append('\u0A17')
            0x0A5B -> append('\u0A1C')
            0x0A5E -> append('\u0A2B')
            0x0A33 -> append('\u0A32')
            0x0A36 -> append('\u0A38')
            0x0A3C -> {}                         // a nukta written separately
            else -> append(c)
        }
    }

    /** A curly apostrophe as a straight one: keyboards type "lord’s", and the translations use both. */
    fun english(s: String): String = s.replace('\u2019', '\'').replace('\u2018', '\'')

    /** Lowercase in English whatever the phone's language, so an I never becomes a dotless one. */
    fun lower(s: String): String = s.lowercase(java.util.Locale.ROOT)

    /** Lowercase Roman letters and spaces only, the nasal mark read as an n (the build writes it "~"). */
    fun romanLetters(s: String): String =
        lower(s).replace("(n)", "n").replace("~", "n").filter { it in 'a'..'z' || it == ' ' }

    /** The first letter of each Roman word. */
    fun initials(roman: String): String =
        romanLetters(roman).split(' ').filter { it.isNotEmpty() }.joinToString("") { it.take(1) }

    /**
     * Roman letters spelled loosely, so "prasad" finds "prasaadh": long vowels as short ones, an h after a consonant
     * dropped, w as v, doubled letters as one.
     */
    fun roman(s: String): String {
        val t = romanLetters(s).replace("aa", "a").replace("ee", "i").replace("oo", "u").replace("w", "v")
        val out = StringBuilder()
        var previous = ' '
        for (c in t) {
            if (c == 'h' && previous in "bcdgjkpst") continue
            if (c == previous && c != ' ') continue
            out.append(c)
            previous = c
        }
        return out.split(' ').filter { it.isNotEmpty() }.joinToString(" ")
    }

    /**
     * A loose consonant outline with no spaces: vowels, h, y, the nasal mark and doubled letters dropped, w read as v.
     * "waheguru" and "vaahiguroo" both give "vgr".
     */
    fun skeleton(s: String): String {
        val t = lower(s).replace("(n)", "").replace("~", "").replace("w", "v")
        val out = StringBuilder()
        var previous = ' '
        for (c in t) {
            if (c !in 'a'..'z' || c in "aeiouyh") continue
            if (c == previous) continue
            out.append(c)
            previous = c
        }
        return out.toString()
    }
}
