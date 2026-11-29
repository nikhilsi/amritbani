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
    /// Gurmukhi as the font draws it. BaniDB writes a bindi or tippi before a vowel sign on 116 lines
    /// ("ਗੁਣਂੀ"), the order of the old ASCII Gurmukhi fonts. Unicode shaping wants the vowel sign
    /// first ("ਗੁਣੀਂ"), or the mark shows on a dotted circle. The data stays exactly as BaniDB has it;
    /// only the drawing swaps the two marks (Nov 28).
    static func displayGurmukhi(_ s: String) -> String {
        guard s.unicodeScalars.contains(where: { $0.value == 0x0A02 || $0.value == 0x0A70 }) else { return s }
        var scalars = Array(s.unicodeScalars)
        var i = 0
        while i + 1 < scalars.count {
            let a = scalars[i].value, b = scalars[i + 1].value
            if (a == 0x0A02 || a == 0x0A70), (0x0A3E...0x0A4C).contains(b) {
                scalars.swapAt(i, i + 1)
                i += 2
            } else {
                i += 1
            }
        }
        var out = String.UnicodeScalarView()
        out.append(contentsOf: scalars)
        return String(out)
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
