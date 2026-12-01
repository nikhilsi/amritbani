import Foundation

/// The timing pipeline's spelling-blind "sound key" for a word, in Swift (#689, Listen). A port of
/// scripts/audio_tools.py: gurmukhi_to_deva, deva_to_iast, sound_key and key_of, step for step, so a word
/// the kirtan model hears gets the same key on the phone as in the Mac trials. Gurbani lines arrive with
/// their keys already made (data/app/kirtan.json), so only the heard side needs this. KirtanSearchTests
/// checks it against keys the Python made.
nonisolated enum SoundKey {
    /// A heard word's key. The word may be in Gurmukhi, Hindi or Roman letters.
    static func key(_ word: String) -> String {
        let scalars = word.unicodeScalars
        if scalars.contains(where: { (0x0A00...0x0A7F).contains($0.value) }) {
            return soundKey(devaToIAST(gurmukhiToDeva(word)))
        }
        if scalars.contains(where: { (0x0900...0x097F).contains($0.value) }) {
            return soundKey(devaToIAST(word))
        }
        return soundKey(word)
    }

    /// Gurmukhi to Hindi letters, letter by letter (audio_tools.gurmukhi_to_deva).
    static func gurmukhiToDeva(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for c in s.unicodeScalars {
            switch c.value {
            case 0x0A70: out.append("\u{0902}")                       // tippi: anusvara
            case 0x0A71: continue                                     // addak doubles the next letter: dropped
            case 0x0A72: out.append("\u{0905}")                       // iri bearer
            case 0x0A73: out.append("\u{0909}")                       // ura bearer
            case 0x0A74: out.append(contentsOf: "\u{0913}\u{0902}".unicodeScalars)    // ੴ
            case 0x0A00...0x0A6F: out.append(UnicodeScalar(c.value - 0x100)!)
            default: out.append(c)
            }
        }
        return String(out)
    }

    private static let vowels: [UInt32: String] = [
        0x0905: "a", 0x0906: "ā", 0x0907: "i", 0x0908: "ī", 0x0909: "u", 0x090A: "ū", 0x090B: "ṛ", 0x0960: "ṝ",
        0x090C: "ḷ", 0x090F: "e", 0x0910: "ai", 0x0913: "o", 0x0914: "au", 0x0911: "o", 0x090D: "e",
    ]
    private static let signs: [UInt32: String] = [
        0x093E: "ā", 0x093F: "i", 0x0940: "ī", 0x0941: "u", 0x0942: "ū", 0x0943: "ṛ", 0x0944: "ṝ", 0x0962: "ḷ",
        0x0947: "e", 0x0948: "ai", 0x094B: "o", 0x094C: "au", 0x0949: "o", 0x0945: "e",
    ]
    private static let consonants: [UInt32: String] = [
        0x0915: "k", 0x0916: "kh", 0x0917: "g", 0x0918: "gh", 0x0919: "ṅ", 0x091A: "c", 0x091B: "ch", 0x091C: "j",
        0x091D: "jh", 0x091E: "ñ", 0x091F: "ṭ", 0x0920: "ṭh", 0x0921: "ḍ", 0x0922: "ḍh", 0x0923: "ṇ", 0x0924: "t",
        0x0925: "th", 0x0926: "d", 0x0927: "dh", 0x0928: "n", 0x092A: "p", 0x092B: "ph", 0x092C: "b", 0x092D: "bh",
        0x092E: "m", 0x092F: "y", 0x0930: "r", 0x0932: "l", 0x0935: "v", 0x0936: "ś", 0x0937: "ṣ", 0x0938: "s",
        0x0939: "h", 0x0933: "ḷ",
    ]
    private static let virama: UInt32 = 0x094D, anusvara: UInt32 = 0x0902, chandrabindu: UInt32 = 0x0901
    private static let visarga: UInt32 = 0x0903, avagraha: UInt32 = 0x093D, nukta: UInt32 = 0x093C

    /// Hindi letters to IAST (audio_tools.deva_to_iast). The avagraha becomes an apostrophe.
    static func devaToIAST(_ text: String) -> String {
        let a = Array(text.unicodeScalars)
        var out = ""
        var i = 0
        while i < a.count {
            let v = a[i].value
            if let base = consonants[v] {
                i += 1
                if i < a.count, a[i].value == nukta { i += 1 }
                if i < a.count, let sign = signs[a[i].value] {
                    out += base + sign
                    i += 1
                } else if i < a.count, a[i].value == virama {
                    out += base
                    i += 1
                } else {
                    out += base + "a"
                }
                continue
            }
            if let vowel = vowels[v] {
                out += vowel
            } else if v == anusvara || v == chandrabindu {
                out += "ṃ"
            } else if v == visarga {
                out += "ḥ"
            } else if v == avagraha {
                out += "'"
            } else if v == 0x0950 {
                out += "oṃ"
            } else if v == nukta || v == 0x200C || v == 0x200D {
                // dropped
            } else {
                out.unicodeScalars.append(a[i])
            }
            i += 1
        }
        return out
    }

    private static let iastFold: [(String, String)] = [
        ("ṛ", "ri"), ("ṝ", "ri"), ("ḷ", "li"), ("ṃ", "m"), ("ḥ", "h"), ("ṅ", "n"), ("ñ", "n"), ("ṇ", "n"),
        ("ṭ", "t"), ("ḍ", "d"), ("ś", "sh"), ("ṣ", "sh"), ("ā", "a"), ("ī", "i"), ("ū", "u"),
    ]
    private static let soundFold: [(String, String)] = [
        ("x", "ks"), ("ksh", "ks"), ("sh", "s"), ("th", "t"), ("dh", "d"), ("bh", "b"), ("ph", "p"), ("kh", "k"),
        ("gh", "g"), ("jh", "j"), ("ch", "c"), ("f", "p"), ("w", "v"), ("ee", "i"), ("oo", "u"), ("ri", "r"),
        ("ru", "r"),
    ]

    /// The coarse key (audio_tools.sound_key): fold IAST marks, drop accents and anything but a to z, fold
    /// sounds that recognizers and spellings mix up, then squeeze repeated letters.
    static func soundKey(_ iast: String) -> String {
        var s = iast.lowercased()
        // Literal replacement, as Python's str.replace: Foundation's default matches "ṝ" against a plain "rā".
        for (from, to) in iastFold { s = s.replacingOccurrences(of: from, with: to, options: .literal) }
        let plain = s.decomposedStringWithCompatibilityMapping.unicodeScalars.filter {
            $0.properties.canonicalCombiningClass == .notReordered
        }
        s = String(String.UnicodeScalarView(plain.filter { (0x61...0x7A).contains($0.value) }))
        for (from, to) in soundFold { s = s.replacingOccurrences(of: from, with: to, options: .literal) }
        var out = ""
        var last: Character?
        for c in s where c != last {
            out.append(c)
            last = c
        }
        return out
    }
}
