import XCTest
@testable import AmritBaniCore

/// Offline search (spec 3.1) on a few lines from ang 1, and on the whole bundled index.
final class SearchLogicTests: XCTestCase {

    private let sample = SearchIndex(
        ids: [1, 2, 3, 4],
        fl: ["ੴਸਨਕਪਨਨਅਮਅਸਗਪ", "ਜ", "ਆਸਜਸ", "ਸਸਨਹਜਸਲਵ"],
        r: ["ikoankaar sat naam karataa purakh nirabhau niravair akaal moorat ajoonee saibha(n) gur prasaadh",
            "jap", "aadh sach jugaadh sach", "sochai soch na hovaiee je sochee lakh vaar"],
        en: ["one universal creator god. the name is truth.", "chant and meditate:",
             "true in the prime, true in the beginning of ages,", "by thinking, he cannot be reduced to thought"])

    func testFirstLettersInGurmukhiFindAVowelByItsBearer() {
        let s = SearchLogic(sample)
        XCTAssertEqual(s.search("ਅਸਜਸ", mode: .firstLetters), [2], "ਅ finds ਆਦਿ")
        XCTAssertEqual(s.search("ਸ ਸ ਨ", mode: .firstLetters), [3], "spaces between letters are fine")
    }

    func testFirstLettersInRomanLetters() {
        let s = SearchLogic(sample)
        XCTAssertEqual(s.search("assj", mode: .firstLetters), [], "not this order")
        XCTAssertEqual(s.search("asjs", mode: .firstLetters), [2])
        XCTAssertEqual(s.search("ssnhj", mode: .firstLetters), [3])
    }

    /// BaniDB has two Dasam Granth lines with no Gurmukhi: a result would open a page that doesn't show them.
    func testALineWithNoGurmukhiIsntFound() {
        let s = SearchLogic(SearchIndex(ids: [7, 8], fl: ["", "ਜ"], r: ["", "jap"], en: ["the lord is one", "the lord is one"]))
        XCTAssertEqual(s.search("lord one", mode: .english), [1])
    }

    func testRomanWordsSpelledLoosely() {
        let s = SearchLogic(sample)
        XCTAssertEqual(s.search("gur prasad", mode: .roman), [0])
        XCTAssertEqual(s.search("sochai soch", mode: .roman), [3])
        XCTAssertEqual(SearchLogic.romanKey("prasaadh"), SearchLogic.romanKey("prasad"))
    }

    func testEnglishReadsACurlyApostropheAsAStraightOne() {
        let s = SearchLogic(SearchIndex(ids: [1, 2, 3], fl: ["ਅ", "ਅ", "ਅ"], r: ["", "", ""],
                                        en: ["the lord's name", "another\u{2019}s wealth", "the lord is in the soul"]))
        for apostrophe in ["'", "\u{2019}"] {
            XCTAssertEqual(s.search("lord\(apostrophe)s", mode: .english), [0])
            XCTAssertEqual(s.search("Another\(apostrophe)s", mode: .english), [1])
        }
    }

    func testEnglishNeedsEveryWord() {
        let s = SearchLogic(sample)
        XCTAssertEqual(s.search("true ages", mode: .english), [2])
        XCTAssertEqual(s.search("true god", mode: .english), [])
    }

    func testTheWholeIndexFindsJapjisOpening() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../data/app/search.json").standardized
        let index = try DataFile.decode(SearchIndex.self, at: url)
        let s = SearchLogic(index)
        let hits = s.search("ਸਸਨਹਜਸਲਵ", mode: .firstLetters)
        XCTAssertTrue(hits.contains { index.ids[$0] == 4 } || hits.contains { index.r[$0].hasPrefix("sochai soch") }, "Japji's first pauri")
        // Common spellings that differ from BaniDB's (step 9 review, finding 3).
        for q in ["waheguru", "satnam", "ik onkar", "ek onkar", "sukhmani sukh amrit prabh naam", "anand bhaya meri maye",
                  "satgur paya", "hukmee hovan aakaar", "vaahiguroo"] {
            XCTAssertFalse(s.search(q, mode: .roman).isEmpty, q)
        }
        let anand = s.search("anand bhaya meri maye", mode: .roman).map { index.r[$0] }
        XCTAssertTrue(anand.contains { $0.hasPrefix("ana~dh bhiaa meree maae") || $0.hasPrefix("anandh bhiaa meree maae") }, "Anand Sahib's first line")
        XCTAssertTrue(s.search("zzzzzz", mode: .roman).isEmpty, "a run of one letter finds nothing")
        // English finds the default translator's words too (step 9 review, finding 2): Ang 1, line 5.
        XCTAssertFalse(s.search("bathes thousands cleansed", mode: .english).isEmpty)
    }
}
