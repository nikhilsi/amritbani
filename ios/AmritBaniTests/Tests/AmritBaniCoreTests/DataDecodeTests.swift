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
                let items = ReaderLogic.items(shown, resolve: resolve)
                XCTAssertEqual(items.count, shown.count, "bani \(summary.id) at length \(length) has lines that don't resolve")
                XCTAssertFalse(items.contains { $0.line.g.isEmpty }, "bani \(summary.id) has an empty line")
            }
        }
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
