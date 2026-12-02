import XCTest
@testable import AmritBaniCore

/// Family voices (#667): the phone times a recording the way the pipeline timed the catalog's. The Swift port
/// (PaathTiming) must give what the Python gives, step by step, on the first 120 lines of Japji Sahib in Khalis
/// recording 1002 with the kirtan model's words (fixture from scripts/trials/2026-12-01-kirtan/paath_fixture.py).
final class PaathTimingTests: XCTestCase {

    private struct Fixture {
        let window: Double
        let overlap: Double
        let romans: [String]
        let keys: [[String]]
        let heardWords: [String]
        let heard: [PaathTiming.Heard]
        let places: [[Any]]
        let windowed: [[Any]]
        let passes: [Bool]
        let wordStarts: [[Double]?]
        let duration: Double
        let familyRomans: [String]
        let familyRows: [[Double]]
        let familyWords: [[Double]?]
    }

    private func fixture() throws -> Fixture {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        url.appendPathComponent("ios/AmritBaniTests/Fixtures/paath-timing.json")
        let d = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let heard = try XCTUnwrap(d["heard"] as? [[Any]])
        return Fixture(
            window: try XCTUnwrap(d["window"] as? Double), overlap: try XCTUnwrap(d["overlap"] as? Double),
            romans: try XCTUnwrap(d["romans"] as? [String]), keys: try XCTUnwrap(d["keys"] as? [[String]]),
            heardWords: heard.map { $0[0] as! String },
            heard: heard.map { PaathTiming.Heard(key: Array(($0[3] as! String).utf8), start: ($0[1] as! NSNumber).doubleValue,
                                                 end: ($0[2] as! NSNumber).doubleValue) },
            places: try XCTUnwrap(d["places"] as? [[Any]]), windowed: try XCTUnwrap(d["windowed"] as? [[Any]]),
            passes: try XCTUnwrap(d["passes"] as? [Bool]),
            wordStarts: try XCTUnwrap(d["wordStarts"] as? [Any]).map { ($0 as? [NSNumber])?.map(\.doubleValue) },
            duration: try XCTUnwrap(d["duration"] as? Double),
            familyRomans: try XCTUnwrap(d["familyRomans"] as? [String]),
            familyRows: try XCTUnwrap(d["familyRows"] as? [[NSNumber]]).map { $0.map(\.doubleValue) },
            familyWords: try XCTUnwrap(d["familyWords"] as? [Any]).map { ($0 as? [NSNumber])?.map(\.doubleValue) })
    }

    private func number(_ x: Any) -> Double? { (x as? NSNumber)?.doubleValue }

    func testKeysMatchThePython() throws {
        let f = try fixture()
        for (k, roman) in f.romans.enumerated() {
            XCTAssertEqual(PaathTiming.lineKeys(roman).map { String(decoding: $0, as: UTF8.self) }, f.keys[k], roman)
        }
        for (word, h) in zip(f.heardWords, f.heard) {
            XCTAssertEqual(SoundKey.key(word), String(decoding: h.key, as: UTF8.self), word)
        }
    }

    func testWholeRecordingPlacesMatchThePython() throws {
        let f = try fixture()
        let places = PaathTiming.lineStarts(f.romans, f.heard)
        XCTAssertEqual(places.count, f.places.count)
        for (k, (p, want)) in zip(places, f.places).enumerated() {
            XCTAssertEqual(p.start!, number(want[0])!, accuracy: 1e-9, "line \(k) start")
            XCTAssertEqual(p.end!, number(want[1])!, accuracy: 1e-9, "line \(k) end")
            XCTAssertEqual(p.matched, want[2] as? Int, "line \(k) matched")
            XCTAssertEqual(p.words, want[3] as? Int, "line \(k) words")
            XCTAssertEqual(p.guessed, want[4] as? Bool, "line \(k) guessed")
        }
        let joined = f.romans.map { PaathTiming.lineKeys($0).flatMap { $0 } }
        XCTAssertEqual(places.indices.map { PaathTiming.passes(joined, $0, places[$0], f.heard) }, f.passes)
    }

    func testWindowedPlacesMatchThePython() throws {
        let f = try fixture()
        let places = PaathTiming.longLineStarts(f.romans, f.heard, window: f.window, overlap: f.overlap)
        XCTAssertEqual(places.count, f.windowed.count)
        for (k, (p, want)) in zip(places, f.windowed).enumerated() {
            if let s = number(want[0]) {
                XCTAssertEqual(p.start ?? -1, s, accuracy: 1e-9, "line \(k) start")
                XCTAssertEqual(p.end ?? -1, number(want[1])!, accuracy: 1e-9, "line \(k) end")
            } else {
                XCTAssertNil(p.start, "line \(k) start")
            }
            XCTAssertEqual(p.matched, want[2] as? Int, "line \(k) matched")
        }
    }

    func testWordStartsMatchThePython() throws {
        let f = try fixture()
        let places = PaathTiming.lineStarts(f.romans, f.heard)
        for (k, want) in f.wordStarts.enumerated() {
            let spoken = PaathTiming.spokenRoman(f.romans[k])
            let got = f.passes[k] && spoken.count >= 2
                ? PaathTiming.wordStarts(spoken, places[k].start!, places[k].end!, f.heard) : nil
            if let want {
                let got = try XCTUnwrap(got, "line \(k)")
                XCTAssertEqual(got.count, want.count, "line \(k)")
                for (a, b) in zip(got, want) { XCTAssertEqual(a, b, accuracy: 1e-9, "line \(k)") }
            } else {
                XCTAssertNil(got, "line \(k)")
            }
        }
    }

    /// The whole recipe a family recording gets (FamilyVoiceTimer): three tries, the most lines lit, then the
    /// pipeline's entries, on the 120 lines with 20 lines in the middle that were never recited; then word starts
    /// from each lit row's own times.
    func testFamilyRowsMatchThePython() throws {
        let f = try fixture()
        let rows = PaathTiming.familyRows(f.familyRomans, f.heard, duration: f.duration)
        XCTAssertEqual(rows.count, f.familyRows.count)
        for (k, (r, want)) in zip(rows, f.familyRows).enumerated() {
            XCTAssertEqual(r.line, Int(want[0]), "row \(k) line")
            XCTAssertEqual(r.start, want[1], accuracy: 0.011, "row \(k) start")
            XCTAssertEqual(r.end, want[2], accuracy: 0.011, "row \(k) end")
            XCTAssertEqual(r.flag, Int(want[3]), "row \(k) flag")
        }
        for (k, (r, want)) in zip(rows, f.familyWords).enumerated() {
            let spoken = PaathTiming.spokenRoman(f.familyRomans[r.line])
            let got = r.flag == 0 && spoken.count >= 2 ? PaathTiming.wordStarts(spoken, r.start, r.end, f.heard) : nil
            if let want {
                let got = try XCTUnwrap(got, "row \(k)")
                XCTAssertEqual(got.count, want.count, "row \(k)")
                for (a, b) in zip(got, want) { XCTAssertEqual(a, b, accuracy: 0.011, "row \(k)") }
            } else {
                XCTAssertNil(got, "row \(k)")
            }
        }
    }

    func testRisingRunAndEntries() {
        // The longest strictly rising run wins; ties in time break it.
        XCTAssertEqual(PaathTiming.inOrder([1, 5, 2, 3, nil, 4]), [1, nil, 2, 3, nil, 4])
        XCTAssertEqual(PaathTiming.inOrder([nil, nil]), [nil, nil])
        // Dark lines share the time between lit ones by words; lines before the first lit one start at 0:00.
        let e = PaathTiming.entries([1, 1, 2, 1], [nil, 10, nil, 20], duration: 30, head: true)
        XCTAssertEqual(e.map(\.line), [0, 1, 2, 3])
        XCTAssertEqual(e.map(\.flag), [1, 0, 1, 0])
        XCTAssertEqual(e.map(\.start), [0, 10, 13.33, 20])
        XCTAssertEqual(e.last?.end, 30)
        XCTAssertTrue(PaathTiming.entries([1], [nil], duration: 5, head: true).isEmpty)
    }
}
