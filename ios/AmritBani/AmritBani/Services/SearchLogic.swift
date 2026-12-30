import Foundation

/// data/app/search.json: per book line, in book order, its first letters (Gurmukhi), Roman letters and
/// English translation, lowercased (spec 3.1, 4.2).
nonisolated struct SearchIndex: Decodable {
    let ids: [Int]
    let fl: [String]
    let r: [String]
    let en: [String]
}

/// Offline search over every line of both books (spec 3.1): by the first letter of each word, the usual
/// way in Gurbani apps, in Gurmukhi or Roman letters; by words in Roman letters; or by English words.
/// Plain Swift, so the tests can run it.
nonisolated struct SearchLogic {

    enum Mode: String, CaseIterable, Identifiable {
        case firstLetters, roman, english
        var id: String { rawValue }
    }

    let ids: [Int]
    private let gurmukhiInitials: [String]
    private let romanInitials: [String]
    private let romanKeys: [String]
    private let skeletons: [String]
    private let english: [String]

    /// Prepares the index once: about a second for 128,000 lines, so do it off the main thread.
    init(_ index: SearchIndex) {
        ids = index.ids
        gurmukhiInitials = index.fl.map(Self.gurmukhiKey)
        romanInitials = index.r.map(Self.initials)
        romanKeys = index.r.map(Self.romanKey)
        skeletons = index.r.map(Self.skeleton)
        english = index.en.map(Self.englishKey)
    }

    /// The most lines a search shows. The results say so when they reach it, and those words name the number.
    static let limit = 200

    /// Up to `limit` matching lines, as places in the index, in book order.
    func search(_ query: String, mode: Mode, limit: Int = SearchLogic.limit) -> [Int] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        var out: [Int] = []
        func scan(_ keys: [String], _ needle: String) {
            guard !needle.isEmpty else { return }
            for i in keys.indices where keys[i].contains(needle) {
                out.append(i)
                if out.count >= limit { return }
            }
        }
        switch mode {
        case .firstLetters:
            if q.unicodeScalars.contains(where: { (0x0A00...0x0A7F).contains($0.value) }) {
                scan(gurmukhiInitials, Self.gurmukhiKey(q.filter { !$0.isWhitespace }))
            } else {
                scan(romanInitials, Self.romanLetters(q).replacingOccurrences(of: " ", with: ""))
            }
        case .roman:
            // Close spellings first, then lines whose loose outline matches (waheguru finds vaahiguroo).
            let key = Self.romanKey(q)
            if key.replacingOccurrences(of: " ", with: "").count >= 2 { scan(romanKeys, key) }
            let outline = Self.skeleton(q)
            if outline.count >= 3, out.count < limit {
                let seen = Set(out)
                for i in skeletons.indices where !seen.contains(i) && skeletons[i].contains(outline) {
                    out.append(i)
                    if out.count >= limit { break }
                }
            }
        case .english:
            let words = Self.englishKey(q.lowercased()).split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init)
            guard !words.isEmpty else { return [] }
            // Not a line with no Gurmukhi (BaniDB has two in the Dasam Granth): its page shows nothing for it.
            for i in english.indices where !gurmukhiInitials[i].isEmpty && words.allSatisfy({ english[i].contains($0) }) {
                out.append(i)
                if out.count >= limit { break }
            }
        }
        return out
    }

    // MARK: Keys

    /// A curly apostrophe as a straight one: iPhone keyboards type "lord’s", and the translations use both.
    static func englishKey(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(of: "\u{2018}", with: "'")
    }

    /// First letters as first-letter search reads them: a vowel by its bearer (ਆ ਐ ਔ as ਅ, ਇ ਈ ਏ as ੲ,
    /// ਉ ਊ ਓ as ੳ) and a dotted letter by its base (ਖ਼ as ਖ), so ਅ finds ਆਦਿ.
    static func gurmukhiKey(_ s: String) -> String {
        var out = ""
        for scalar in s.unicodeScalars {
            switch scalar.value {
            case 0x0A06, 0x0A10, 0x0A14: out.unicodeScalars.append("\u{0A05}")
            case 0x0A07, 0x0A08, 0x0A0F: out.unicodeScalars.append("\u{0A72}")
            case 0x0A09, 0x0A0A, 0x0A13: out.unicodeScalars.append("\u{0A73}")
            case 0x0A59: out.unicodeScalars.append("\u{0A16}")
            case 0x0A5A: out.unicodeScalars.append("\u{0A17}")
            case 0x0A5B: out.unicodeScalars.append("\u{0A1C}")
            case 0x0A5E: out.unicodeScalars.append("\u{0A2B}")
            case 0x0A33: out.unicodeScalars.append("\u{0A32}")
            case 0x0A36: out.unicodeScalars.append("\u{0A38}")
            case 0x0A3C: break                                  // a nukta written separately
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    /// Lowercase Roman letters and spaces only, the nasal mark read as an n (the build writes it "~").
    static func romanLetters(_ s: String) -> String {
        String(s.lowercased().replacingOccurrences(of: "(n)", with: "n").replacingOccurrences(of: "~", with: "n")
            .filter { ("a"..."z").contains($0) || $0 == " " })
    }

    /// A loose consonant outline with no spaces: vowels, h, y, the nasal mark and doubled letters
    /// dropped, w read as v. "waheguru" and "vaahiguroo" both give "vgr", "satnam" and "sat naam" give
    /// "stnm", "amrit" and "a(n)mirat" give "mrt" (step 9 review, finding 3).
    static func skeleton(_ s: String) -> String {
        let t = s.lowercased().replacingOccurrences(of: "(n)", with: "").replacingOccurrences(of: "~", with: "")
            .replacingOccurrences(of: "w", with: "v")
        var out = ""
        var previous: Character = " "
        for ch in t where ("a"..."z").contains(ch) && !"aeiouyh".contains(ch) {
            if ch == previous { continue }
            out.append(ch)
            previous = ch
        }
        return out
    }

    /// The first letter of each Roman word.
    static func initials(_ roman: String) -> String {
        String(romanLetters(roman).split(separator: " ").compactMap(\.first))
    }

    /// Roman letters spelled loosely, so "prasad" finds "prasaadh": long vowels as short ones, an h
    /// after a consonant dropped, w as v, doubled letters as one.
    static func romanKey(_ s: String) -> String {
        var t = romanLetters(s)
        for (long, short) in [("aa", "a"), ("ee", "i"), ("oo", "u"), ("w", "v")] {
            t = t.replacingOccurrences(of: long, with: short)
        }
        var out = ""
        var previous: Character = " "
        for ch in t {
            if ch == "h", "bcdgjkpst".contains(previous) { continue }
            if ch == previous, ch != " " { continue }
            out.append(ch)
            previous = ch
        }
        return out.split(separator: " ").joined(separator: " ")
    }
}
