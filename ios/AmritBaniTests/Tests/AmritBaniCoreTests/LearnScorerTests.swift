import XCTest
@testable import AmritBaniCore

/// Learn (#645): the strict alignment must give what the Mac trial's Python gave (learn_trial.py --fixture: 40 takes
/// of Japji Sahib by a second Khalis reciter, every fourth with a planted skipped word), and the marks and tips follow
/// GitaVani's order.
final class LearnScorerTests: XCTestCase {
    private struct Fixture: Decodable {
        struct Case: Decodable {
            let words: [String]
            let heard: [String]
            let costs: [Double?]
        }
        let cases: [Case]
    }

    func testStrictAlignmentMatchesThePython() throws {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        url.appendPathComponent("ios/AmritBaniTests/Fixtures/learn-scoring.json")
        let f = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        XCTAssertEqual(f.cases.count, 40)
        for (n, c) in f.cases.enumerated() {
            let got = LearnScorer.costs(LearnScorer.keys(c.words), c.heard.map { Array($0.utf8) })
            XCTAssertEqual(got.count, c.costs.count, "case \(n)")
            for (k, (a, b)) in zip(got, c.costs).enumerated() {
                if let b { XCTAssertEqual(a ?? -1, b, accuracy: 1e-9, "case \(n) word \(k)") } else { XCTAssertNil(a, "case \(n) word \(k)") }
            }
        }
    }

    private func words(_ s: String) -> [KirtanDecoder.Word] {
        s.split(separator: " ").enumerated().map { KirtanDecoder.Word(text: String($1), start: Double($0), end: Double($0) + 0.5) }
    }

    func testMarksAndTips() {
        let line = ["sat", "naam", "karataa", "purakh"]
        // All heard: all right.
        var r = LearnScorer.score(line, heard: words("sat naam karataa purakh"), notChecked: [])
        XCTAssertEqual(r.marks, [.right, .right, .right, .right])
        XCTAssertEqual(r.tip, .allRight)
        // One left out: skipped, named.
        r = LearnScorer.score(line, heard: words("sat karataa purakh"), notChecked: [])
        XCTAssertEqual(r.marks[1], .skipped)
        XCTAssertEqual(r.tip, .skipped(1))
        // One said wrong: slipped.
        r = LearnScorer.score(line, heard: words("sat naam bolo purakh"), notChecked: [])
        XCTAssertEqual(r.marks[2], .slipped)
        XCTAssertEqual(r.tip, .slipped(2))
        // Stopped after two words: ended early, not a list of skipped words.
        r = LearnScorer.score(line, heard: words("sat naam"), notChecked: [])
        XCTAssertEqual(r.tip, .endedEarly)
        // A word the model can't hear in the voice never counts against the learner.
        r = LearnScorer.score(line, heard: words("sat bolo karataa purakh"), notChecked: [1])
        XCTAssertEqual(r.marks[1], .notChecked)
        XCTAssertEqual(r.tip, .allRight)
        // Nothing heard at all.
        XCTAssertEqual(LearnScorer.score(line, heard: [], notChecked: []).marks, [.skipped, .skipped, .skipped, .skipped])
    }

    func testFirstLetters() {
        XCTAssertEqual(LearnScorer.firstLetters("ਸਤਿ ਨਾਮੁ ਕਰਤਾ ਪੁਰਖੁ ॥"), "ਸ ਨ ਕ ਪ")
    }
}
