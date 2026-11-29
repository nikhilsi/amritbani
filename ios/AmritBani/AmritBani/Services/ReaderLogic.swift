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
}

extension ReaderLogic {
    /// Bani-only lines have IDs from here up (scripts/build_app_data.py, BANI_ONLY_BASE).
    static let baniOnlyBase = 1_000_000

    /// A bani's rows. `resolve` turns a line ID into its line; IDs it can't resolve are skipped
    /// (the validator guarantees there are none in shipped data).
    static func items(_ baniLines: [BaniLine], resolve: (Int) -> Line?) -> [ReaderItem] {
        var items: [ReaderItem] = []
        var previous: Line?
        for entry in baniLines {
            guard let id = entry.id, let line = resolve(id) else { continue }
            let heading = (entry.hd ?? 0) > 0
            items.append(ReaderItem(id: items.count, line: line, heading: heading,
                                    shabadBreak: heading || startsShabad(line, after: previous)))
            previous = line
        }
        return items
    }

    /// One page's rows, with a break wherever a new shabad starts.
    static func items(_ lines: [Line]) -> [ReaderItem] {
        var previous: Line?
        return lines.enumerated().map { position, line in
            defer { previous = line }
            return ReaderItem(id: position, line: line, heading: false, shabadBreak: startsShabad(line, after: previous))
        }
    }
}
