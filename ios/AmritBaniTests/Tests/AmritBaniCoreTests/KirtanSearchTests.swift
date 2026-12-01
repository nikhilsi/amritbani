import XCTest
@testable import AmritBaniCore

/// Listen (#689): the Swift sound keys and search must match the Python ones the Mac trials measured
/// (scripts/trials/2026-12-01-kirtan). The answers come from fixtures.py, run on 40 saved kirtan-model
/// transcripts: the Python's keys and its top three shabads with their scores.
final class KirtanSearchTests: XCTestCase {

    private struct Fixture: Decodable {
        struct Case: Decodable {
            let clip: String
            let words: [String]
            let keys: [String]
            let top: [[Double]]
        }
        let cases: [Case]
    }

    private func root() -> URL {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }      // .../Tests/AmritBaniCoreTests/file -> repo root
        return url
    }

    private func fixture() throws -> Fixture {
        let url = root().appendingPathComponent("ios/AmritBaniTests/Fixtures/kirtan-search.json")
        return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
    }

    func testSoundKeysMatchThePython() throws {
        for c in try fixture().cases {
            XCTAssertEqual(KirtanSearch.heardKeys(c.words), c.keys, "\(c.clip): keys differ")
        }
        // A few words by hand, from Japji Sahib and the trials.
        XCTAssertEqual(SoundKey.key("ਮੇਰੋ"), "mero")
        XCTAssertEqual(SoundKey.key("ਸੁੰਦਰ"), "sumdara")
        XCTAssertEqual(SoundKey.key("ੴ"), "om")
        XCTAssertEqual(SoundKey.key("सच्चु"), "sacu", "a doubled letter squeezes to one")
    }

    func testSearchMatchesThePython() throws {
        let url = root().appendingPathComponent("data/app/kirtan.json")
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw XCTSkip("data/app isn't built. Run scripts/build_app_data.py first.")
        }
        let t0 = Date()
        let file = try JSONDecoder().decode(KirtanIndexFile.self, from: Data(contentsOf: url))
        let t1 = Date()
        let search = KirtanSearch(file)
        print("[kirtan] decode \(String(format: "%.2f", t1.timeIntervalSince(t0))) s, index \(String(format: "%.2f", Date().timeIntervalSince(t1))) s")
        var firstSame = 0, cases = 0
        for c in try fixture().cases {
            let tf = Date()
            let got = search.find(c.keys)
            if cases == 0 { print("[kirtan] one search \(String(format: "%.3f", Date().timeIntervalSince(tf))) s") }
            cases += 1
            XCTAssertEqual(got.map(\.shabad), c.top.map { Int($0[0]) }, "\(c.clip): top three differ")
            for (g, want) in zip(got, c.top) {
                XCTAssertEqual(g.score, want[1], accuracy: 1e-6, "\(c.clip): shabad \(g.shabad)'s score differs")
            }
            if got.first?.shabad == c.top.first.map({ Int($0[0]) }) { firstSame += 1 }
        }
        XCTAssertEqual(firstSame, cases)
    }

    func testLeadAndTooLittleHeard() {
        let a = KirtanSearch.Result(shabad: 1, score: 0.7, lineId: 10)
        let b = KirtanSearch.Result(shabad: 2, score: 0.55, lineId: 20)
        XCTAssertEqual(KirtanSearch.lead([a, b]), 0.15, accuracy: 1e-9)
        XCTAssertEqual(KirtanSearch.lead([a]), 0.7, accuracy: 1e-9)
        XCTAssertEqual(KirtanSearch.lead([]), 0)
        XCTAssertEqual(KirtanSearch.heardKeys(["ਹਰਿ", "ਹਰਿ", "ਹਰਿ", "ਹਰਿ"]).count, 2, "a held word counts twice at most")
    }

    func testDecoderJoinsPiecesIntoWords() {
        // Pieces: 0 "▁ਮੇ", 1 "ਰੋ", 2 "▁ਸੁੰ", 3 "ਦਰ"; 4 is the blank. A repeat of the frame before is the same piece.
        let vocab = ["\u{2581}ਮੇ", "ਰੋ", "\u{2581}ਸੁੰ", "ਦਰ"]
        let best = [4, 0, 0, 1, 4, 4, 2, 2, 4, 3, 4, 4]
        let words = KirtanDecoder.words(best: best, blank: 4, vocab: vocab, seconds: 1.2)
        XCTAssertEqual(words.map(\.text), ["ਮੇਰੋ", "ਸੁੰਦਰ"])
        XCTAssertEqual(words[0].start, 0.1, accuracy: 1e-9)
        XCTAssertEqual(words[1].start, 0.6, accuracy: 1e-9)
        XCTAssertEqual(words[1].end, 1.2, accuracy: 1e-9)
        XCTAssertEqual(KirtanDecoder.words(best: [4, 4], blank: 4, vocab: vocab, seconds: 1), [], "only blanks: nothing heard")
        // A piece split by a blank counts twice, as CTC means it.
        XCTAssertEqual(KirtanDecoder.words(best: [0, 4, 0], blank: 4, vocab: vocab, seconds: 1).map(\.text), ["ਮੇ", "ਮੇ"])
    }
}
