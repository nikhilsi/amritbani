import CoreML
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
            let planted: Bool
            let ref: [Double]
            let take: [Double]
        }
        let cases: [Case]
    }

    private func root() -> URL {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return url
    }

    private func fixture() throws -> Fixture {
        try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: root().appendingPathComponent("ios/AmritBaniTests/Fixtures/learn-scoring.json")))
    }

    /// The whole chain the app runs, with the app's Core ML model: the voice's own line (Khalis 1002) sets Not
    /// checked, a second reciter's line (2002) is the learner's take, read with AudioClip as the app reads it.
    /// Correct takes should come out mostly Right, and the planted skipped word should be caught. Skips when the
    /// model or the recordings aren't on this Mac.
    func testTheWholeChainOnARealTake() async throws {
        let dir = root().appendingPathComponent("data/raw/tools/kirtan-model")
        let package = dir.appendingPathComponent("kirtan-int8-fp32.mlpackage")
        let khalis = root().appendingPathComponent("data/raw/audio/khalis")
        guard FileManager.default.fileExists(atPath: package.path),
              FileManager.default.fileExists(atPath: khalis.appendingPathComponent("2002.m4a").path) else {
            throw XCTSkip("The Core ML model or the Khalis recordings aren't on this Mac.")
        }
        let model = try KirtanModel(compiledModel: try await MLModel.compileModel(at: package),
                                    vocabulary: dir.appendingPathComponent("edge-vocab.json"))
        var right = 0, checked = 0, caught = 0, planted = 0, plain = 0, plainAll = 0
        for c in try fixture().cases {
            let reference = try model.words(AudioClip.samples(khalis.appendingPathComponent("1002.m4a"), from: c.ref[0], to: c.ref[1]))
            let take = try model.words(AudioClip.samples(khalis.appendingPathComponent("2002.m4a"), from: c.take[0], to: c.take[1]))
            // Not checked comes from the voice's own line, which never has the planted word: work it out on the
            // line's real words, then make room for the planted one at index 1.
            let real = c.planted ? [c.words[0]] + c.words.dropFirst(2) : c.words
            var unchecked = LearnScorer.notChecked(real, reference: reference)
            if c.planted { unchecked = Set(unchecked.map { $0 >= 1 ? $0 + 1 : $0 }) }
            let marks = LearnScorer.score(c.words, heard: take, notChecked: unchecked).marks
            plain += LearnScorer.score(c.words, heard: take, notChecked: []).marks.enumerated()
                .filter { !(c.planted && $0.offset == 1) && $0.element == .right }.count
            plainAll += c.words.count - (c.planted ? 1 : 0)
            for (k, m) in marks.enumerated() where m != .notChecked {
                if c.planted && k == 1 {
                    planted += 1
                    caught += m == .right ? 0 : 1
                } else {
                    checked += 1
                    right += m == .right ? 1 : 0
                }
            }
        }
        print("Learn chain: \(right) of \(checked) correct words Right; \(caught) of \(planted) planted skipped words caught; without Not checked \(plain) of \(plainAll)")
        // These 40 lines with this reciter are harder than the trial's average: the trial's own model marks 73% of
        // them Right before Not checked, against 90% over all 336 lines and three reciters. A guard, not a target.
        XCTAssertGreaterThan(Double(right) / Double(max(1, checked)), 0.75, "\(right) of \(checked) correct words Right")
        XCTAssertGreaterThan(planted, 0)
        XCTAssertEqual(caught, planted, "planted skipped words caught")
    }

    func testStrictAlignmentMatchesThePython() throws {
        let f = try fixture()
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
        // Nothing heard at all: its own tip, never "all right" (review finding 1).
        r = LearnScorer.score(line, heard: [], notChecked: [])
        XCTAssertEqual(r.marks, [.skipped, .skipped, .skipped, .skipped])
        XCTAssertEqual(r.tip, .nothingHeard)
        XCTAssertEqual(LearnScorer.score(line, heard: [], notChecked: [0, 1, 2, 3]).tip, .nothingHeard)
        // No word can be checked: never "all right", so a take from memory can't mark it learned.
        XCTAssertEqual(LearnScorer.score(line, heard: words("bolo bolo"), notChecked: [0, 1, 2, 3]).tip, .cantCheck)
        // A slip before a short take's end is named first; "didn't finish" only when nothing else is wrong.
        XCTAssertEqual(LearnScorer.score(line, heard: words("bolo naam"), notChecked: []).tip, .slipped(0))
        // One word missing at the end is named.
        XCTAssertEqual(LearnScorer.score(line, heard: words("sat naam karataa"), notChecked: []).tip, .skipped(3))
    }

    func testFirstLetters() {
        XCTAssertEqual(LearnScorer.firstLetters("ਸਤਿ ਨਾਮੁ ਕਰਤਾ ਪੁਰਖੁ ॥"), "ਸ ਨ ਕ ਪ")
    }
}
