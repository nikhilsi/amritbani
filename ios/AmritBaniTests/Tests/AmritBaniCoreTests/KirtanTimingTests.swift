import XCTest
@testable import AmritBaniCore

/// Recordings of a shabad (#804): the app's timing gives the same rows as scripts/kirtan_timing.py, on a kirtan
/// with talk, repeats and a long gap (fixture from scripts/trials/2026-12-31-kirtan-lines/fixture.py).
final class KirtanTimingTests: XCTestCase {

    private struct Fixture: Decodable {
        struct Words: Decodable { let g: String; let pieces: [[Int]] }
        let vocab: [String]
        let lines: [String]
        let duration: Double
        let frames: Int
        let used: [Int]
        let top: [Int]
        let topScore: [Int]
        let scores: String
        let rows: [[Double]]
        let words: [Words]
    }

    private func fixture() throws -> Fixture {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        url.appendPathComponent("ios/AmritBaniTests/Fixtures/kirtan-timing.json")
        return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
    }

    func testRowsMatchThePython() throws {
        let f = try fixture()
        let index = KirtanTiming.index(f.vocab)
        let tracker = KirtanTiming.Tracker(f.lines.map { KirtanTiming.spoken($0).map { KirtanTiming.pieces($0, index) } }, blank: 256)
        let data = try XCTUnwrap(Data(base64Encoded: f.scores))
        let values = data.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        XCTAssertEqual(values.count, f.frames * f.used.count)
        for t in 0..<f.frames {
            var e = [Float](repeating: -125, count: 257)
            for (i, p) in f.used.enumerated() { e[p] = Float(values[t * f.used.count + i]) / 256 }
            e[f.top[t]] = Float(f.topScore[t]) / 256
            e.withUnsafeBufferPointer { tracker.feed($0) }
        }
        XCTAssertEqual(KirtanTiming.rows(tracker, duration: f.duration), f.rows)
    }

    func testWordsAreCutAsThePythonCutsThem() throws {
        let f = try fixture()
        let index = KirtanTiming.index(f.vocab)
        for w in f.words {
            XCTAssertEqual(KirtanTiming.spoken(w.g).map { KirtanTiming.pieces($0, index) }, w.pieces, w.g)
        }
    }

    /// The rows play as any recording's do: in time order, a word time for every spoken word, never going back.
    func testRowsPlay() throws {
        let f = try fixture()
        var last = 0.0
        for r in f.rows {
            XCTAssertGreaterThanOrEqual(r[1], last)
            XCTAssertGreaterThan(r[2], r[1])
            last = r[1]
            guard r[3] == 0 else { continue }
            let words = [r[1]] + r[4...]
            XCTAssertEqual(words.count, KirtanTiming.spoken(f.lines[Int(r[0])]).count)
            XCTAssertEqual(words, words.sorted())
        }
        // The talk at the start is dark, and so is the talk in the middle.
        XCTAssertGreaterThan(f.rows[0][1], 20)
        XCTAssertTrue(f.rows.contains { $0[3] == 1 && $0[2] - $0[1] > 20 })
    }

    /// A made-up shabad of two one-word lines: sung, repeated, gone back to, and nothing in a silence.
    func testRepeatsAndSilence() {
        let blank = 3
        func frame(_ p: Int) -> [Float] { (0..<4).map { $0 == p ? -0.01 : -9 } }
        let one = KirtanTiming.Tracker([[[0], [1]], [[2]]], blank: blank)
        func sing(_ p: [Int]) { for x in p { for _ in 0..<15 { frame(x).withUnsafeBufferPointer { one.feed($0) } }
                                             for _ in 0..<15 { frame(blank).withUnsafeBufferPointer { one.feed($0) } } } }
        sing([0, 1, 0, 1, 2])
        // Line 1, line 1 again as its own row. Line 2 is one piece long, half a second: too short to light.
        XCTAssertEqual(KirtanTiming.rows(one, duration: 6).map { $0[0] }, [0, 0])
        let silent = KirtanTiming.Tracker([[[0]]], blank: blank)
        for _ in 0..<200 { frame(blank).withUnsafeBufferPointer { silent.feed($0) } }
        XCTAssertEqual(KirtanTiming.rows(silent, duration: 8), [])
        XCTAssertEqual(KirtanTiming.rows(KirtanTiming.Tracker([], blank: blank), duration: 8), [])
    }
}
