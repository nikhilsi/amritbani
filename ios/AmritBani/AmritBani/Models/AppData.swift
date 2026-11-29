import Foundation

// The bundled data written by scripts/build_app_data.py into data/app/ and copied into the app as "Data".
// Short JSON keys keep the bundle small. The coding keys spell them out.

/// data/app/version.json
nonisolated struct DataVersion: Decodable {
    let dataVersion: String
    let fetchedAt: String
    let builtAt: String
    let lines: [String: Int]
    let banis: Int
}

/// data/app/library.json
nonisolated struct LibraryData: Decodable {
    let sets: [BaniSet]
    let baniGroups: [BaniGroup]
    let banis: [BaniSummary]
    let raags: [Raag]
    let dasamCompositions: [DasamComposition]
}

nonisolated struct BaniSet: Decodable, Hashable, Identifiable {
    let key: String
    let name: String
    let banis: [Int]
    var id: String { key }
}

nonisolated struct BaniGroup: Decodable, Hashable {
    let name: String
    let banis: [Int]
}

nonisolated struct BaniSummary: Decodable, Hashable, Identifiable {
    let id: Int
    /// Gurmukhi name
    let g: String?
    /// Roman name
    let r: String?
}

nonisolated struct DasamComposition: Decodable, Hashable {
    let name: String
    let startPage: Int
}

/// A raag section of Sri Guru Granth Sahib Ji, from BaniDB's raag list.
nonisolated struct Raag: Decodable, Hashable, Identifiable {
    let raagID: Int
    let unicode: String?
    let english: String?
    /// For example "Jap (1-8)".
    let withPage: String?

    var id: Int { raagID }

    enum CodingKeys: String, CodingKey {
        case raagID = "RaagID", unicode = "RaagUnicode", english = "RaagEnglish", withPage = "RaagWithPage"
    }

    /// The first and last ang, read from `withPage`.
    var angs: ClosedRange<Int>? {
        guard let text = withPage, let match = text.firstMatch(of: /\((\d+)-(\d+)\)/),
              let first = Int(match.1), let last = Int(match.2), first <= last else { return nil }
        return first...last
    }
}

/// data/app/pages/{G,D}/NNNN.json
nonisolated struct Page: Decodable {
    let source: String
    let page: Int
    let lines: [Line]
}

/// One line of Gurbani. `id` is the BaniDB book verse ID (spec 2).
nonisolated struct Line: Decodable, Identifiable, Hashable {
    let id: Int
    /// Gurmukhi
    let g: String
    /// Roman letters
    let r: String
    /// Hindi letters
    let h: String
    /// Pause marks: [word position, type]
    let v: [[VisraamPart]]?
    /// Shabad ID
    let s: Int?
    /// Writer ID
    let w: Int?
    /// Raag ID
    let rg: Int?
    /// Translations: language, then translator key, then text
    let t: [String: [String: String]]?
    /// Punjabi word meanings
    let pm: String?
}

/// One element of a visraam pair, which mixes a number (the word position) and a letter (the type).
nonisolated enum VisraamPart: Decodable, Hashable {
    case position(Int)
    case kind(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let n = try? container.decode(Int.self) {
            self = .position(n)
        } else {
            self = .kind(try container.decode(String.self))
        }
    }
}

/// data/app/banis/NNN.json
nonisolated struct Bani: Decodable {
    let id: Int
    let name: BaniName
    let lines: [BaniLine]
}

nonisolated struct BaniName: Decodable {
    let g: String?
    let r: String?
}

nonisolated struct BaniLine: Decodable {
    /// The canonical line ID: a book verse ID, or 1,000,000 plus a bani verse ID for a bani-only line.
    let id: Int?
    /// SGPC, Medium, Taksal, Buddha Dal flags (1 when the line is recited at that length).
    let len: [Int]
    /// 1 for a heading line.
    let hd: Int?
}

/// data/app/charset.json, written by validate_app_data.py for the font check.
nonisolated struct CharEntry: Decodable, Identifiable {
    let cp: String
    let char: String
    let name: String
    let count: Int
    /// The first line that uses this character, to see it in context.
    let exampleId: Int
    /// "G", "D", or "bani" for a bani-only line.
    let exampleSource: String
    /// The ang or page. For a bani-only line, the ID of the bani it comes from.
    let examplePage: Int
    let exampleText: String
    var id: String { cp }
}
