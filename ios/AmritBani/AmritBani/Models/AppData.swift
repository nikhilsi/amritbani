import Foundation

// The bundled data written by scripts/build_app_data.py into data/app/ and copied into the app as "Data".
// Short JSON keys keep the bundle small. The coding keys spell them out.

/// Reads one bundled file. The app and the test package (ios/AmritBaniTests) both decode through here.
nonisolated enum DataFile {
    static func decode<T: Decodable>(_ type: T.Type, at url: URL) throws -> T {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(T.self, from: Data(contentsOf: url))
    }
}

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
    /// Translator names by language, in picker order: [[key, name], ...]. The first is the default.
    let translators: [String: [[String]]]

    /// The translator keys and names for one language, in picker order.
    func translatorOptions(_ language: String) -> [(key: String, name: String)] {
        (translators[language] ?? []).compactMap { $0.count == 2 ? ($0[0], $0[1]) : nil }
    }
}

nonisolated struct BaniSet: Decodable, Hashable, Identifiable {
    let key: String
    let name: String
    let banis: [Int]
    var id: String { key }
}

nonisolated struct BaniGroup: Decodable, Hashable, Identifiable {
    let key: String
    let name: String
    let banis: [Int]
    var id: String { key }
}

nonisolated struct BaniSummary: Decodable, Hashable, Identifiable {
    let id: Int
    /// Gurmukhi name
    let g: String?
    /// BaniDB's Roman spelling ("japujee saahib")
    let r: String?
    /// Hindi letters
    let h: String?
    /// English name from the library file ("Japji Sahib")
    let e: String?

    var englishName: String { e ?? r ?? "" }
}

nonisolated struct DasamComposition: Decodable, Hashable, Identifiable {
    let name: String
    /// The Dasam Granth page where it starts. Most start mid-page.
    let page: Int
    /// For "Further compositions" (page 1428): the banis it holds, listed instead of pages.
    let banis: [Int]?
    var id: Int { page }
}

/// A raag section of Sri Guru Granth Sahib Ji. The build takes the ang range from the lines themselves.
nonisolated struct Raag: Decodable, Hashable, Identifiable {
    let id: Int
    /// Gurmukhi name
    let g: String?
    /// English name ("Raag Gauri")
    let e: String?
    /// First and last ang
    let angs: [Int]

    var angRange: ClosedRange<Int> {
        let first = angs.first ?? 1
        return first...max(first, angs.last ?? first)
    }
}

/// data/app/index.json: every line ID with its source ("G" or "D") and page, sorted by ID.
nonisolated struct LineIndex: Decodable {
    let ids: [Int]
    let src: [String]
    let page: [Int]

    /// Where a book line lives. Binary search on the sorted IDs.
    func locate(_ id: Int) -> (source: String, page: Int)? {
        var low = 0, high = ids.count - 1
        while low <= high {
            let mid = (low + high) / 2
            if ids[mid] == id { return (src[mid], page[mid]) }
            if ids[mid] < id { low = mid + 1 } else { high = mid - 1 }
        }
        return nil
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
            // The build writes numbers, but BaniDB sends some positions as strings ("0"): accept both.
            let text = try container.decode(String.self)
            self = Int(text).map { .position($0) } ?? .kind(text)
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
    /// BaniDB's header flag: 1 or 2 for heading lines (two levels), 0 for a line of Gurbani.
    let hd: Int?
    /// BaniDB's paragraph number: a pauri, verse or stanza. Breaks go where it changes.
    let pg: Int?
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

// MARK: Recordings (spec 4.3, 4.4)

/// data/app/audio.json: the recordings the app can play, written by build_app_data.py from data/timings.
nonisolated struct AudioCatalog: Decodable {
    /// "https://audio.amritbani.app/"; each track's file is relative to it.
    var baseUrl: String
    let tracks: [AudioTrack]
    /// The whole books, one entry per book and voice (step 7). Missing in data built before them.
    let books: [BookAudioSummary]?
}

/// audio.json "books": a whole book in one voice (spec 4.3).
nonisolated struct BookAudioSummary: Decodable, Hashable, Identifiable {
    /// "sggs-dgs", "dasam-dgs", "sggs-sethi": the file books/<key>.json.
    let key: String
    /// "G" or "D".
    let source: String
    let voice: String
    let voiceId: Int
    let recordings: Int
    let bytes: Int
    let duration: Double
    let passRate: Double
    var id: String { key }
}

/// data/app/books/<key>.json: a whole book's recordings in one voice, and where each page starts.
nonisolated struct BookAudio: Decodable {
    let key: String
    let source: String
    let voice: String
    let voiceId: Int
    let recordings: [BookRecording]
    /// By page number: [track, seconds, early]. Early is 1 when the page's first line is dark and the
    /// start is the lit line before it, a little early rather than a guess that might cut the first words.
    let pageStarts: [String: [Double]]
}

nonisolated struct BookRecording: Decodable, Hashable {
    let track: Int
    let file: String
    let source: String
    let duration: Double
    let bytes: Int
    /// The first and last lines it recites, as places in the book's line order (the timing rows).
    let firstLine: Int?
    let lastLine: Int
    /// The first and last page it recites.
    let pages: [Int]?
    let passRate: Double
}

nonisolated struct AudioTrack: Decodable, Hashable, Identifiable {
    let track: Int
    let bani: Int
    let voice: String
    let voiceId: Int
    /// The tradition lengths it recites, measured from the lines it times: "sgpc", "medium", "taksal", "buddhaDal".
    let lengths: [String]
    let file: String
    let duration: Double?
    let bytes: Int
    let source: String
    let passRate: Double
    /// False for a recording with no line timings (spec 3.3): Dukh Bhanjani Sahib, which is sung.
    let timed: Bool?
    var id: Int { track }
    var isTimed: Bool { timed != false }

    func url(base: String) -> URL? { URL(string: base + file) }
}

extension AudioTrack {
    /// A whole book's recording, as the player takes it (no bani, no lengths).
    init(book: BookAudio, recording r: BookRecording) {
        self.init(track: r.track, bani: 0, voice: book.voice, voiceId: book.voiceId, lengths: [], file: r.file,
                  duration: r.duration, bytes: r.bytes, source: r.source, passRate: r.passRate, timed: true)
    }
}

/// data/app/timings/<track>.json: one entry per recited line, in time order.
nonisolated struct TrackTiming: Decodable {
    let track: Int?
    /// The bani, for a daily recording; a whole book's recordings have none.
    let bani: Int?
    /// [line ID, start seconds, end seconds, flag, row, then the start of each word after the first]:
    /// flag 0 passed the check, 1 failed and isn't lit. Row is the line's place in the bani, since a bani
    /// can hold the same line twice; for a whole book, its place in the book's line order. The word starts
    /// (#673, scripts/word_timings.py) come only on lit lines whose words were heard; one per spoken word
    /// after the first (ReaderLogic.spokenWordIndices).
    let lines: [[Double]]

    var entries: [TimingEntry] {
        lines.compactMap { row in
            guard row.count >= 5 else { return nil }
            let words = row.count > 5 ? [row[1]] + row[5...] : []
            return TimingEntry(lineId: Int(row[0]), start: row[1], end: row[2], passed: row[3] == 0, row: Int(row[4]),
                               wordStarts: words)
        }
    }
}

nonisolated struct TimingEntry: Equatable {
    let lineId: Int
    let start: Double
    let end: Double
    let passed: Bool
    /// The line's place in the bani's full list of lines (all lengths), as in data/app/banis.
    let row: Int
    /// When each spoken word starts, the first at `start`; empty when the line lights as a whole (#673).
    var wordStarts: [Double] = []
}
