package com.omspark.amritbani.speech

import java.text.Normalizer

/**
 * The timing pipeline's spelling-blind "sound key" for a word, ported from iOS's SoundKey.swift, itself a port of
 * scripts/audio_tools.py. A word the kirtan model hears gets the same key here as on the iPhone and in the Mac trials.
 * Gurbani lines arrive with their keys already made (kirtan.bin). The order of the folds matters.
 */
object SoundKey {
    /** A heard word's key. The word may be in Gurmukhi, Hindi or Roman letters. */
    fun key(word: String): String = when {
        word.any { it.code in 0x0A00..0x0A7F } -> soundKey(devaToIast(gurmukhiToDeva(word)))
        word.any { it.code in 0x0900..0x097F } -> soundKey(devaToIast(word))
        else -> soundKey(word)
    }

    /** Gurmukhi to Hindi letters, letter by letter (audio_tools.gurmukhi_to_deva). */
    fun gurmukhiToDeva(s: String): String = buildString {
        for (c in s) when (c.code) {
            0x0A70 -> append('\u0902')                  // tippi: anusvara
            0x0A71 -> {}                                // addak doubles the next letter: dropped
            0x0A72 -> append('\u0905')                  // iri bearer
            0x0A73 -> append('\u0909')                  // ura bearer
            0x0A74 -> append("\u0913\u0902")            // ੴ
            in 0x0A00..0x0A6F -> append((c.code - 0x100).toChar())
            else -> append(c)
        }
    }

    private val vowels: Map<Int, String> = mapOf(
        0x0905 to "a", 0x0906 to "ā", 0x0907 to "i", 0x0908 to "ī", 0x0909 to "u", 0x090A to "ū", 0x090B to "ṛ",
        0x0960 to "ṝ", 0x090C to "ḷ", 0x090F to "e", 0x0910 to "ai", 0x0913 to "o", 0x0914 to "au", 0x0911 to "o",
        0x090D to "e",
    )
    private val signs: Map<Int, String> = mapOf(
        0x093E to "ā", 0x093F to "i", 0x0940 to "ī", 0x0941 to "u", 0x0942 to "ū", 0x0943 to "ṛ", 0x0944 to "ṝ",
        0x0962 to "ḷ", 0x0947 to "e", 0x0948 to "ai", 0x094B to "o", 0x094C to "au", 0x0949 to "o", 0x0945 to "e",
    )
    private val consonants: Map<Int, String> = mapOf(
        0x0915 to "k", 0x0916 to "kh", 0x0917 to "g", 0x0918 to "gh", 0x0919 to "ṅ", 0x091A to "c", 0x091B to "ch",
        0x091C to "j", 0x091D to "jh", 0x091E to "ñ", 0x091F to "ṭ", 0x0920 to "ṭh", 0x0921 to "ḍ", 0x0922 to "ḍh",
        0x0923 to "ṇ", 0x0924 to "t", 0x0925 to "th", 0x0926 to "d", 0x0927 to "dh", 0x0928 to "n", 0x092A to "p",
        0x092B to "ph", 0x092C to "b", 0x092D to "bh", 0x092E to "m", 0x092F to "y", 0x0930 to "r", 0x0932 to "l",
        0x0935 to "v", 0x0936 to "ś", 0x0937 to "ṣ", 0x0938 to "s", 0x0939 to "h", 0x0933 to "ḷ",
    )
    private const val VIRAMA = 0x094D
    private const val ANUSVARA = 0x0902
    private const val CHANDRABINDU = 0x0901
    private const val VISARGA = 0x0903
    private const val AVAGRAHA = 0x093D
    private const val NUKTA = 0x093C

    /** Hindi letters to IAST (audio_tools.deva_to_iast). The avagraha becomes an apostrophe. */
    fun devaToIast(text: String): String {
        val out = StringBuilder()
        var i = 0
        while (i < text.length) {
            val v = text[i].code
            val base = consonants[v]
            if (base != null) {
                i += 1
                if (i < text.length && text[i].code == NUKTA) i += 1
                val sign = if (i < text.length) signs[text[i].code] else null
                if (sign != null) {
                    out.append(base).append(sign)
                    i += 1
                } else if (i < text.length && text[i].code == VIRAMA) {
                    out.append(base)
                    i += 1
                } else {
                    out.append(base).append('a')
                }
                continue
            }
            val vowel = vowels[v]
            when {
                vowel != null -> out.append(vowel)
                v == ANUSVARA || v == CHANDRABINDU -> out.append('ṃ')
                v == VISARGA -> out.append('ḥ')
                v == AVAGRAHA -> out.append('\'')
                v == 0x0950 -> out.append("oṃ")
                v == NUKTA || v == 0x200C || v == 0x200D -> {}      // dropped
                else -> out.append(text[i])
            }
            i += 1
        }
        return out.toString()
    }

    private val iastFold = listOf(
        "ṛ" to "ri", "ṝ" to "ri", "ḷ" to "li", "ṃ" to "m", "ḥ" to "h", "ṅ" to "n", "ñ" to "n", "ṇ" to "n",
        "ṭ" to "t", "ḍ" to "d", "ś" to "sh", "ṣ" to "sh", "ā" to "a", "ī" to "i", "ū" to "u",
    )
    private val soundFold = listOf(
        "x" to "ks", "ksh" to "ks", "sh" to "s", "th" to "t", "dh" to "d", "bh" to "b", "ph" to "p", "kh" to "k",
        "gh" to "g", "jh" to "j", "ch" to "c", "f" to "p", "w" to "v", "ee" to "i", "oo" to "u", "ri" to "r",
        "ru" to "r",
    )

    /**
     * The coarse key (audio_tools.sound_key): fold IAST marks, drop accents and anything but a to z, fold sounds that
     * recognizers and spellings mix up, then squeeze repeated letters.
     */
    fun soundKey(iast: String): String {
        var s = iast.lowercase()                        // English rules, whatever the phone's language
        for ((from, to) in iastFold) s = s.replace(from, to)
        s = Normalizer.normalize(s, Normalizer.Form.NFKD).filter { it in 'a'..'z' }
        for ((from, to) in soundFold) s = s.replace(from, to)
        val out = StringBuilder()
        for (c in s) if (out.isEmpty() || out.last() != c) out.append(c)
        return out.toString()
    }
}
