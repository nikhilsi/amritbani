import Foundation

/// The reader's rules in plain Swift, with no SwiftUI, so the test package can compile them
/// (spec 7). The views call these; the tests in ios/AmritBaniTests check them.
nonisolated enum ReaderLogic {

    // MARK: Tradition length (spec 3.6)

    /// The lines of a bani recited at one tradition length (a `TraditionLength.flagIndex`).
    static func lines(_ lines: [BaniLine], atLength flagIndex: Int) -> [BaniLine] {
        lines.filter { $0.id != nil && $0.len.indices.contains(flagIndex) && $0.len[flagIndex] == 1 }
    }

    /// Whether a bani's text changes with the tradition length. True for Rehras Sahib, Chaupai Sahib,
    /// Kirtan Sohila and Aarti in BaniDB's data.
    static func lengthVaries(_ lines: [BaniLine]) -> Bool {
        guard let first = lines.first?.len else { return false }
        return lines.contains { $0.len != first }
    }

    // MARK: Translations (spec 3.2, 3.6)

    /// The translation to show under a line: the preferred translator when this line has that one,
    /// else the first in the library's order that it has. Nil when the line has none in that language.
    static func translation(in line: Line, language: String, preferred: String?, order: [String]) -> (key: String, text: String)? {
        guard let options = line.t?[language] else { return nil }
        if let key = preferred, let text = options[key], !text.isEmpty { return (key, text) }
        for key in order {
            if let text = options[key], !text.isEmpty { return (key, text) }
        }
        guard let key = options.keys.sorted().first(where: { !(options[$0] ?? "").isEmpty }) else { return nil }
        return (key, options[key] ?? "")
    }

    /// The translation a reader sees: in the chosen language, or in English on a line that has none in it
    /// (BaniDB has no Hindi on the Dasam Granth, Jaap Sahib among it). Nil when the reader chose none.
    static func shownTranslation(in line: Line, language: String, preferred: [String: String],
                                 order: (String) -> [String]) -> (language: String, key: String, text: String)? {
        guard !language.isEmpty else { return nil }
        for lang in language == "en" ? ["en"] : [language, "en"] {
            if let t = translation(in: line, language: lang, preferred: preferred[lang], order: order(lang)) {
                return (lang, t.key, t.text)
            }
        }
        return nil
    }

    // MARK: Sharing (spec 3.8)

    /// A line as text, sent with its card: the Gurmukhi, the letters the reader has on under it, the translation with
    /// its translator, and where it is.
    static func shareText(_ line: Line, roman: Bool, hindi: Bool, translation: String?, translator: String?, place: String) -> String {
        var parts = [displayGurmukhi(line.g)]
        if roman, !line.r.isEmpty { parts.append(line.r) }
        if hindi, !line.h.isEmpty { parts.append(line.h) }
        if let translation { parts.append("\"\(displayGurmukhi(translation))\"" + (translator.map { " (\($0))" } ?? "")) }
        return (parts + [place]).joined(separator: "\n")
    }

    // MARK: Pause marks (spec 3.2)

    enum Pause: Equatable { case main, light }

    struct Word: Equatable {
        let text: String
        let pause: Pause?
    }

    /// The Gurmukhi split into words, each with the pause that follows it. BaniDB's `sttm` scheme gives
    /// [word position from 0, "v" for a main pause or "y" for a light one].
    static func words(_ gurmukhi: String, visraam: [[VisraamPart]]?) -> [Word] {
        var pauses: [Int: Pause] = [:]
        for pair in visraam ?? [] {
            var position: Int?
            var kind: String?
            for part in pair {
                switch part {
                case .position(let n): position = n
                case .kind(let k): kind = k
                }
            }
            if let position, let kind {
                pauses[position] = kind == "v" ? .main : .light
            }
        }
        return gurmukhi.split(separator: " ").enumerated().map { Word(text: String($1), pause: pauses[$0]) }
    }

    // MARK: The word being recited (#673)

    enum Script { case gurmukhi, roman, hindi }

    /// The spoken words of a line, as indexes into its space-separated words: those with a letter in them.
    /// Dandas and verse numbers aren't spoken. scripts/word_timings.py counts Gurmukhi and Roman words the
    /// same way, and gives word times only when the two counts agree, so the n-th word time is the n-th
    /// spoken word in either script. Hindi letters are converted from the Gurmukhi letter by letter, and
    /// keep ੴ as it is.
    static func spokenWordIndices(_ words: [String], script: Script) -> [Int] {
        words.indices.filter { i in
            words[i].unicodeScalars.contains { c in
                let v = c.value
                switch script {
                case .gurmukhi:
                    return (0x0A05...0x0A39).contains(v) || (0x0A59...0x0A5E).contains(v) || (0x0A72...0x0A74).contains(v)
                case .roman:
                    return (0x41...0x5A).contains(v) || (0x61...0x7A).contains(v)
                case .hindi:
                    return (0x0904...0x0939).contains(v) || (0x0950...0x0950).contains(v) || (0x0958...0x0961).contains(v)
                        || (0x0972...0x097F).contains(v) || v == 0x0A74
                }
            }
        }
    }

    /// Which of a line's space-separated words to light for the spoken word `spoken` (counting from 0), or
    /// nil when this script's words don't line up with the word times (`count` spoken words).
    static func litWordPosition(_ words: [String], script: Script, spoken: Int, count: Int) -> Int? {
        let indices = spokenWordIndices(words, script: script)
        guard indices.count == count, indices.indices.contains(spoken) else { return nil }
        return indices[spoken]
    }

    // MARK: Layout

    /// Pages in each book: Sri Guru Granth Sahib Ji's angs and the Dasam Granth's pages.
    static let pageCount = ["G": 1430, "D": 1428]

    /// A new shabad starts here: the reader adds space above it (spec 3.2).
    static func startsShabad(_ line: Line, after previous: Line?) -> Bool {
        guard let previous, let shabad = line.s else { return false }
        return shabad != previous.s
    }

    /// The Dasam Granth composition that a page belongs to: the last one starting on or before it.
    static func composition(forPage page: Int, in compositions: [DasamComposition]) -> DasamComposition? {
        compositions.last { $0.page <= page }
    }

    /// The pages a composition covers: from its start to the page before the next one starts (or to the
    /// end of the book). A composition that starts mid-page shares that page with the one before.
    static func pages(of composition: DasamComposition, in compositions: [DasamComposition]) -> ClosedRange<Int> {
        let last = pageCount["D"] ?? 1428
        guard let i = compositions.firstIndex(of: composition) else { return composition.page...composition.page }
        let next = compositions.dropFirst(i + 1).first?.page
        return composition.page...max(composition.page, next.map { $0 - 1 } ?? last)
    }

    /// The raag sections an ang belongs to (an ang where one raag ends and the next begins has two).
    static func raags(forAng ang: Int, in raags: [Raag]) -> [Raag] {
        raags.filter { $0.angRange.contains(ang) }
    }
}

/// One row in a reader: a line, whether it's a heading, and whether a new shabad starts there.
nonisolated struct ReaderItem: Identifiable {
    /// The row's position in the reader. A bani can repeat a line, so the line ID isn't unique.
    let id: Int
    let line: Line
    let heading: Bool
    let shabadBreak: Bool
    /// In a bani, the line's place in the bani's full list of lines (all lengths), which is what the
    /// timing files point at. Nil on a book page.
    var baniRow: Int? = nil
}

nonisolated extension ReaderLogic {
    /// Bani-only lines have IDs from here up (scripts/build_app_data.py, BANI_ONLY_BASE).
    static let baniOnlyBase = 1_000_000

    /// A bani's rows, at one tradition length when `flagIndex` is given. A break goes before a heading, a
    /// new shabad or a new paragraph (pauri, verse or stanza). `resolve` turns a line ID into its line; IDs it can't resolve are skipped (the validator
    /// guarantees there are none in shipped data), and so are lines with no Gurmukhi (two in BaniDB,
    /// library.json known_empty_lines).
    static func items(_ baniLines: [BaniLine], atLength flagIndex: Int? = nil, resolve: (Int) -> Line?) -> [ReaderItem] {
        var items: [ReaderItem] = []
        var previous: (line: Line, paragraph: Int?)?
        for (row, entry) in baniLines.enumerated() {
            if let flagIndex, !(entry.len.indices.contains(flagIndex) && entry.len[flagIndex] == 1) { continue }
            guard let id = entry.id, let line = resolve(id), !line.g.isEmpty else { continue }
            let heading = (entry.hd ?? 0) > 0
            let newParagraph = previous != nil && entry.pg != nil && entry.pg != previous?.paragraph
            items.append(ReaderItem(id: items.count, line: line, heading: heading,
                                    shabadBreak: heading || newParagraph || startsShabad(line, after: previous?.line),
                                    baniRow: row))
            previous = (line, entry.pg)
        }
        return items
    }

    /// One page's rows, with a break wherever a new shabad starts. Lines with no Gurmukhi are skipped.
    static func items(_ lines: [Line]) -> [ReaderItem] {
        var items: [ReaderItem] = []
        var previous: Line?
        for line in lines where !line.g.isEmpty {
            items.append(ReaderItem(id: items.count, line: line, heading: false, shabadBreak: startsShabad(line, after: previous)))
            previous = line
        }
        return items
    }

    /// The translator keys a set of lines has in one language, so a picker offers only what's on screen.
    static func translatorKeys(in lines: [Line], language: String) -> Set<String> {
        var keys = Set<String>()
        for line in lines {
            for (key, text) in line.t?[language] ?? [:] where !text.isEmpty { keys.insert(key) }
        }
        return keys
    }
}

extension ReaderLogic {
    /// Gurmukhi as the font draws it. BaniDB keeps the typing order of the old ASCII Gurmukhi fonts on
    /// a few hundred lines, and Unicode shaping draws those marks on a dotted circle. The data stays
    /// exactly as BaniDB has it; only the drawing changes, in two steps (step 9 review, finding 1, tested
    /// on every book line with CoreText and Sant Lipi: lines with a dotted circle went from 194 to 7, all
    /// BaniDB typos, and none draws worse than BaniDB's own order):
    /// 1. A run of bindi, tippi or addak moves after the vowel signs that follow it, and after a following
    ///    virama and consonant ("ਗੁਣਂੀ" draws as "ਗੁਣੀਂ", "ਸੱੁਧ" as "ਸੁੱਧ").
    /// 2. ੲ or ੳ with a vowel sign is drawn as the vowel letter, as Unicode asks ("ਜਾੲਂੀ" as "ਜਾਈਂ").
    /// Spaces and words are never touched, so the pause-mark positions still line up.
    static func displayGurmukhi(_ s: String) -> String {
        guard s.unicodeScalars.contains(where: { [0x0A02, 0x0A70, 0x0A71, 0x0A72, 0x0A73].contains($0.value) }) else { return s }
        var a = s.unicodeScalars.map(\.value)
        func isMark(_ v: UInt32) -> Bool { v == 0x0A02 || v == 0x0A70 || v == 0x0A71 }
        func isVowelSign(_ v: UInt32) -> Bool { (0x0A3E...0x0A4C).contains(v) || v == 0x0A51 || v == 0x0A75 }
        func isConsonant(_ v: UInt32) -> Bool { (0x0A15...0x0A39).contains(v) || (0x0A59...0x0A5E).contains(v) }
        var i = 0
        while i < a.count {
            guard isMark(a[i]) else { i += 1; continue }
            var j = i + 1
            while j < a.count, isMark(a[j]) { j += 1 }
            // Between two vowel signs on one letter ("ਤਾਂੈ", a BaniDB typo), moving it only draws worse.
            if i > 0, isVowelSign(a[i - 1]), j < a.count, isVowelSign(a[j]) { i = j; continue }
            var k = j
            if k + 1 < a.count, a[k] == 0x0A4D, isConsonant(a[k + 1]) { k += 2 }
            while k < a.count, isVowelSign(a[k]) { k += 1 }
            if k > j {
                let marks = Array(a[i..<j])
                a.removeSubrange(i..<j)
                a.insert(contentsOf: marks, at: k - marks.count)
                i = k
            } else {
                i = j
            }
        }
        let iri: [UInt32: UInt32] = [0x0A3F: 0x0A07, 0x0A40: 0x0A08, 0x0A47: 0x0A0F]
        let ura: [UInt32: UInt32] = [0x0A41: 0x0A09, 0x0A42: 0x0A0A, 0x0A4B: 0x0A13]
        var out: [UInt32] = []
        for v in a {
            if out.last == 0x0A72, let m = iri[v] { out[out.count - 1] = m; continue }
            if out.last == 0x0A73, let m = ura[v] { out[out.count - 1] = m; continue }
            out.append(v)
        }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: out.compactMap(UnicodeScalar.init))
        return String(view)
    }
}

extension ReaderLogic {
    /// A space that lets a line break, except before a danda (। or ॥, often with a verse number), which
    /// never starts a line in printed Gurbani: there the space is followed by a word joiner (U+2060), which
    /// allows no break beside it and keeps the full space (a no-break space draws narrow in Sant Lipi).
    static func space(before word: String) -> String {
        guard let first = word.unicodeScalars.first else { return " " }
        return first.value == 0x0964 || first.value == 0x0965 ? " \u{2060}" : " "
    }

    /// A word with no break inside it: Unicode lets a line break after a danda even mid-word, which split
    /// "॥੧॥" on Dukh Bhanjani Sahib. A word joiner after a danda that has more of the word after it.
    static func unbroken(_ word: String) -> String {
        guard word.unicodeScalars.contains(where: { $0.value == 0x0964 || $0.value == 0x0965 }) else { return word }
        var out = String.UnicodeScalarView()
        let scalars = Array(word.unicodeScalars)
        for (i, c) in scalars.enumerated() {
            out.append(c)
            if (c.value == 0x0964 || c.value == 0x0965), i + 1 < scalars.count { out.append("\u{2060}") }
        }
        return String(out)
    }

    /// The whole line joined that way, for places that draw it as one string.
    static func keepingDandasAttached(_ s: String) -> String {
        let words = s.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        guard words.count > 1 else { return unbroken(s) }
        var out = unbroken(words[0])
        for w in words.dropFirst() { out += space(before: w) + unbroken(w) }
        return out
    }
}
