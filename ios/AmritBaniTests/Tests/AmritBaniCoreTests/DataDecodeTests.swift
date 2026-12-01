import XCTest
@testable import AmritBaniCore

/// Spec 6, steps 1 and 3: every bundled file decodes with the app's models, and every bani resolves.
/// Reads data/app, which scripts/build_app_data.py writes; skips when it isn't built.
final class DataDecodeTests: XCTestCase {

    private func dataDir() throws -> URL {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }      // .../Tests/AmritBaniCoreTests/file -> repo root
        let dir = url.appendingPathComponent("data/app")
        guard FileManager.default.fileExists(atPath: dir.appendingPathComponent("version.json").path) else {
            throw XCTSkip("data/app isn't built. Run scripts/fetch_banidb.py and scripts/build_app_data.py first.")
        }
        return dir
    }

    private func pageURL(_ dir: URL, _ source: String, _ n: Int) -> URL {
        dir.appendingPathComponent("pages/\(source)/\(String(format: "%04d", n)).json")
    }

    func testEveryBundledFileDecodes() throws {
        let dir = try dataDir()
        let library = try DataFile.decode(LibraryData.self, at: dir.appendingPathComponent("library.json"))
        let version = try DataFile.decode(DataVersion.self, at: dir.appendingPathComponent("version.json"))
        let index = try DataFile.decode(LineIndex.self, at: dir.appendingPathComponent("index.json"))
        _ = try DataFile.decode([String: Line].self, at: dir.appendingPathComponent("bani_only.json"))
        _ = try DataFile.decode([CharEntry].self, at: dir.appendingPathComponent("charset.json"))

        var linesBySource: [String: Int] = [:]
        for (source, count) in ReaderLogic.pageCount {
            for n in 1...count {
                let page = try DataFile.decode(Page.self, at: pageURL(dir, source, n))
                XCTAssertEqual(page.source, source)
                XCTAssertEqual(page.page, n)
                XCTAssertFalse(page.lines.isEmpty, "\(source) \(n) has no lines")
                linesBySource[source, default: 0] += page.lines.count
            }
        }
        XCTAssertEqual(linesBySource, version.lines)
        XCTAssertEqual(linesBySource.values.reduce(0, +), index.ids.count)
        XCTAssertEqual(index.ids, index.ids.sorted(), "index.json must be sorted for binary search")

        let baniFiles = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent("banis").path)
        XCTAssertEqual(baniFiles.filter { $0.hasSuffix(".json") }.count, library.banis.count)
        for summary in library.banis {
            _ = try DataFile.decode(Bani.self, at: dir.appendingPathComponent("banis/\(String(format: "%03d", summary.id)).json"))
            XCTAssertNotNil(summary.e, "bani \(summary.id) has no English name")
        }
    }

    /// Every line of every bani, at all four lengths, resolves to a full line through the same
    /// function the reader uses.
    func testEveryBaniResolvesAtEveryLength() throws {
        let dir = try dataDir()
        let library = try DataFile.decode(LibraryData.self, at: dir.appendingPathComponent("library.json"))
        let index = try DataFile.decode(LineIndex.self, at: dir.appendingPathComponent("index.json"))
        let baniOnly = try DataFile.decode([String: Line].self, at: dir.appendingPathComponent("bani_only.json"))
        var pages: [String: Page] = [:]
        func resolve(_ id: Int) -> Line? {
            if id >= ReaderLogic.baniOnlyBase { return baniOnly[String(id)] }
            guard let place = index.locate(id) else { return nil }
            let key = "\(place.source)\(place.page)"
            if pages[key] == nil { pages[key] = try? DataFile.decode(Page.self, at: pageURL(dir, place.source, place.page)) }
            return pages[key]?.lines.first { $0.id == id }
        }
        for summary in library.banis {
            let bani = try DataFile.decode(Bani.self, at: dir.appendingPathComponent("banis/\(String(format: "%03d", summary.id)).json"))
            for length in 0..<4 {
                let shown = ReaderLogic.lines(bani.lines, atLength: length)
                XCTAssertFalse(shown.isEmpty, "bani \(summary.id) has no lines at length \(length)")
                let items = ReaderLogic.items(bani.lines, atLength: length, resolve: resolve)
                XCTAssertEqual(items.count, shown.count, "bani \(summary.id) at length \(length) has lines that don't resolve")
                XCTAssertFalse(items.contains { $0.line.g.isEmpty }, "bani \(summary.id) has an empty line")
            }
        }
    }

    /// The daily banis show their pause marks and their pauri breaks (the reader review, Nov 28: Jaap Sahib
    /// had lost every pause mark, and Anand Sahib ran its 40 pauris together).
    func testDailyBanisHavePauseMarksAndVerseBreaks() throws {
        let dir = try dataDir()
        let index = try DataFile.decode(LineIndex.self, at: dir.appendingPathComponent("index.json"))
        let baniOnly = try DataFile.decode([String: Line].self, at: dir.appendingPathComponent("bani_only.json"))
        func resolve(_ id: Int) -> Line? {
            if id >= ReaderLogic.baniOnlyBase { return baniOnly[String(id)] }
            guard let place = index.locate(id),
                  let page = try? DataFile.decode(Page.self, at: pageURL(dir, place.source, place.page)) else { return nil }
            return page.lines.first { $0.id == id }
        }
        for (id, minBreaks) in [(2, 38), (4, 40), (6, 10), (9, 25), (10, 40)] {
            let bani = try DataFile.decode(Bani.self, at: dir.appendingPathComponent("banis/\(String(format: "%03d", id)).json"))
            let items = ReaderLogic.items(ReaderLogic.lines(bani.lines, atLength: 0), resolve: resolve)
            // Every line BaniDB marks must show its pauses (Jaap Sahib marks 71 of its 808 lines).
            let marked = items.filter { !($0.line.v ?? []).isEmpty }.count
            let paused = items.filter { ReaderLogic.words($0.line.g, visraam: $0.line.v).contains { $0.pause != nil } }.count
            XCTAssertGreaterThan(marked, 0, "bani \(id) has no pause data")
            XCTAssertEqual(paused, marked, "bani \(id): \(marked) lines have pause data but only \(paused) show it")
            XCTAssertGreaterThanOrEqual(items.filter(\.shabadBreak).count, minBreaks, "bani \(id) runs its verses together")
        }
    }

    /// Step 4: the track list and every timing file decode with the app's models, and every timed line
    /// is a line of its bani.
    func testRecordingsAndTimingsDecode() throws {
        let dir = try dataDir()
        let catalog = try DataFile.decode(AudioCatalog.self, at: dir.appendingPathComponent("audio.json"))
        XCTAssertEqual(catalog.baseUrl, "https://audio.amritbani.app/")
        XCTAssertFalse(catalog.tracks.isEmpty)
        for track in catalog.tracks where track.isTimed {   // an untimed recording has no timing file
            XCTAssertNotNil(track.url(base: catalog.baseUrl))
            let timing = try DataFile.decode(TrackTiming.self, at: dir.appendingPathComponent("timings/\(track.track).json"))
            let entries = timing.entries
            XCTAssertEqual(entries.count, timing.lines.count, "track \(track.track) has a malformed entry")
            XCTAssertEqual(entries.map(\.start), entries.map(\.start).sorted(), "track \(track.track) is out of time order")
            let bani = try DataFile.decode(Bani.self, at: dir.appendingPathComponent("banis/\(String(format: "%03d", track.bani)).json"))
            // Each row points at its own line in the bani (a bani can hold a line twice).
            XCTAssertTrue(entries.allSatisfy { bani.lines.indices.contains($0.row) && bani.lines[$0.row].id == $0.lineId },
                          "track \(track.track) has a row that isn't its line")
            // A reciter may go back a line or two to repeat; a long jump back means the mapping broke.
            let lit = entries.filter(\.passed)
            let jumps = zip(lit, lit.dropFirst()).filter { $1.row < $0.row - 3 }
            XCTAssertTrue(jumps.isEmpty, "track \(track.track) jumps back from row \(jumps.first?.0.row ?? 0) to \(jumps.first?.1.row ?? 0)")
        }
        // Bhai Jarnail Singh's Rehras (1021) around 952 s, where Khalis skips a position (pipeline review, Nov 28).
        let rehras = try DataFile.decode(TrackTiming.self, at: dir.appendingPathComponent("timings/1021.json")).entries
        for (lineId, near) in [(87307, 951.6), (87308, 953.1), (87309, 956.6)] {
            XCTAssertEqual(rehras.first { $0.lineId == lineId }.map { ($0.start * 10).rounded() / 10 }, near, "Rehras line \(lineId)")
        }
        XCTAssertNil(rehras.first { $0.lineId == 39134 && $0.start < 1000 }, "an Anand Sahib line lit inside the Savaiya")
        // Word times (#673): every word time has its spoken Gurmukhi word, and the times run in order
        // inside the line.
        try checkWordTimes(dir, tracks: catalog.tracks.filter(\.isTimed).map(\.track) + (catalog.books ?? []).flatMap { b in
            try DataFile.decode(BookAudio.self, at: dir.appendingPathComponent("books/\(b.key).json")).recordings.map(\.track)
        })
        // Japji Sahib in the default voice, the first milestone (spec 6, step 5).
        let japji = PlaybackLogic.track(forBani: 2, length: "sgpc", preferredVoice: nil, in: catalog.tracks)
        XCTAssertEqual(japji?.track.voiceId, PlaybackLogic.defaultVoiceId)
    }

    private func checkWordTimes(_ dir: URL, tracks: [Int]) throws {
        var text: [Int: (g: String, r: String)] = [:]
        for (source, count) in ReaderLogic.pageCount {
            for n in 1...count {
                for line in try DataFile.decode(Page.self, at: pageURL(dir, source, n)).lines { text[line.id] = (line.g, line.r) }
            }
        }
        for (id, line) in try DataFile.decode([String: Line].self, at: dir.appendingPathComponent("bani_only.json")) {
            text[Int(id) ?? 0] = (line.g, line.r)
        }
        func split(_ s: String) -> [String] { s.split(separator: " ").map(String.init) }
        var lit = 0, worded = 0
        for track in tracks {
            let entries = try DataFile.decode(TrackTiming.self, at: dir.appendingPathComponent("timings/\(track).json")).entries
            for e in entries where e.passed {
                lit += 1
                guard !e.wordStarts.isEmpty else { continue }
                worded += 1
                let line = text[e.lineId] ?? ("", "")
                // Swift's own split, against the counts the Python word step used (review finding 7).
                XCTAssertEqual(ReaderLogic.spokenWordIndices(split(line.g), script: .gurmukhi).count, e.wordStarts.count,
                               "track \(track) line \(e.lineId): word times don't match its spoken Gurmukhi words")
                XCTAssertEqual(ReaderLogic.spokenWordIndices(split(line.r), script: .roman).count, e.wordStarts.count,
                               "track \(track) line \(e.lineId): word times don't match its Roman words")
                // Each word lit at least a tick of the app's 0.1 s clock, the last before the line ends.
                let gaps = zip(e.wordStarts, e.wordStarts.dropFirst() + [e.end]).map { $1 - $0 }
                XCTAssertTrue(gaps.allSatisfy { $0 >= 0.099 }, "track \(track) line \(e.lineId): a word lit under 0.1 s: \(e.wordStarts)")
            }
        }
        XCTAssertGreaterThan(Double(worded) / Double(max(lit, 1)), 0.85, "most lit lines have word times")
    }

    /// Spec 3.6: four banis vary by tradition length, and Buddha Dal is the longest in each.
    func testFourBanisVaryByLength() throws {
        let dir = try dataDir()
        let library = try DataFile.decode(LibraryData.self, at: dir.appendingPathComponent("library.json"))
        var varying: [Int] = []
        for summary in library.banis {
            let bani = try DataFile.decode(Bani.self, at: dir.appendingPathComponent("banis/\(String(format: "%03d", summary.id)).json"))
            guard ReaderLogic.lengthVaries(bani.lines) else { continue }
            varying.append(summary.id)
            let counts = (0..<4).map { ReaderLogic.lines(bani.lines, atLength: $0).count }
            XCTAssertEqual(counts.max(), counts[3], "bani \(summary.id): Buddha Dal should be the longest, got \(counts)")
        }
        XCTAssertEqual(varying.sorted(), [9, 21, 22, 23], "Chaupai Sahib, Rehras Sahib, Aarti and Kirtan Sohila")
    }
}
