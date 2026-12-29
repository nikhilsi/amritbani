import XCTest
@testable import AmritBaniCore

/// The reader's rules on small, hand-made examples.
final class ReaderLogicTests: XCTestCase {

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    private func line(id: Int = 1, g: String = "ਆਦਿ ਸਚੁ ਜੁਗਾਦਿ ਸਚੁ ॥", v: String = "null", s: String = "null", t: String = "null") throws -> Line {
        try decode(Line.self, #"{"id":\#(id),"g":"\#(g)","r":"r","h":"h","v":\#(v),"s":\#(s),"t":\#(t)}"#)
    }

    // MARK: Pause marks

    func testWordsCarryTheirPauses() throws {
        let l = try line(v: #"[[1,"v"],[2,"y"]]"#)
        let words = ReaderLogic.words(l.g, visraam: l.v)
        XCTAssertEqual(words.map(\.text), ["ਆਦਿ", "ਸਚੁ", "ਜੁਗਾਦਿ", "ਸਚੁ", "॥"])
        XCTAssertEqual(words.map(\.pause), [nil, .main, .light, nil, nil])
    }

    func testPausePositionsGivenAsStringsStillCount() throws {
        // BaniDB sends some positions as "0" rather than 0 (the reader review, Nov 28).
        let l = try line(v: #"[["1","v"]]"#)
        XCTAssertEqual(ReaderLogic.words(l.g, visraam: l.v).map(\.pause), [nil, .main, nil, nil, nil])
    }

    func testWordsWithoutPauseMarks() throws {
        let l = try line()
        XCTAssertTrue(ReaderLogic.words(l.g, visraam: l.v).allSatisfy { $0.pause == nil })
    }

    // MARK: Translations

    func testTranslationPrefersTheChosenTranslator() throws {
        let l = try line(t: #"{"en":{"bdb":"A","ms":"B"}}"#)
        XCTAssertEqual(ReaderLogic.translation(in: l, language: "en", preferred: "ms", order: ["bdb", "ms"])?.text, "B")
    }

    func testTranslationFallsBackInTheLibraryOrder() throws {
        let l = try line(t: #"{"pu":{"ms":"M","ss":"S"}}"#)
        // The chosen translator (ft) has nothing on this line: the first in order that it has wins.
        XCTAssertEqual(ReaderLogic.translation(in: l, language: "pu", preferred: "ft", order: ["ss", "ft", "ms"])?.key, "ss")
    }

    func testTranslationSkipsEmptyTextAndMissingLanguages() throws {
        let l = try line(t: #"{"en":{"bdb":"","ms":"B"}}"#)
        XCTAssertEqual(ReaderLogic.translation(in: l, language: "en", preferred: "bdb", order: ["bdb", "ms"])?.key, "ms")
        XCTAssertNil(ReaderLogic.translation(in: l, language: "hi", preferred: nil, order: []))
    }

    /// The text sent with a share card has the letters the reader has on, Hindi ones too (Nikhil, Dec 28).
    func testShareTextHasTheLettersThatAreOn() {
        let line = Line(id: 1, g: "ਜਪੁ", r: "jap", h: "जपु", v: nil, s: nil, w: nil, rg: nil, t: nil, pm: nil)
        XCTAssertEqual(ReaderLogic.shareText(line, roman: true, hindi: true, translation: "Chant", translator: "A", place: "Ang 1"),
                       "ਜਪੁ\njap\nजपु\n\"Chant\" (A)\nAng 1")
        XCTAssertEqual(ReaderLogic.shareText(line, roman: false, hindi: true, translation: nil, translator: nil, place: "Ang 1"), "ਜਪੁ\nजपु\nAng 1")
        XCTAssertEqual(ReaderLogic.shareText(line, roman: false, hindi: false, translation: nil, translator: nil, place: "Ang 1"), "ਜਪੁ\nAng 1")
        let bare = Line(id: 2, g: "ਜਪੁ", r: "", h: "", v: nil, s: nil, w: nil, rg: nil, t: nil, pm: nil)
        XCTAssertEqual(ReaderLogic.shareText(bare, roman: true, hindi: true, translation: nil, translator: nil, place: "Ang 1"), "ਜਪੁ\nAng 1", "no empty lines")
    }

    func testShownTranslationFallsBackToEnglishLineByLine() throws {
        let order: (String) -> [String] = { _ in [] }
        // No Hindi on this line (as on the Dasam Granth) and an empty Punjabi one: English shows instead.
        let l = try line(t: #"{"en":{"bdb":"E"},"pu":{"ss":""}}"#)
        XCTAssertEqual(ReaderLogic.shownTranslation(in: l, language: "hi", preferred: [:], order: order)?.language, "en")
        XCTAssertEqual(ReaderLogic.shownTranslation(in: l, language: "pu", preferred: [:], order: order)?.text, "E")
        XCTAssertNil(ReaderLogic.shownTranslation(in: l, language: "", preferred: [:], order: order))
        // A line with Hindi keeps it.
        let h = try line(t: #"{"en":{"bdb":"E"},"hi":{"ss":"H"}}"#)
        XCTAssertEqual(ReaderLogic.shownTranslation(in: h, language: "hi", preferred: [:], order: order)?.text, "H")
    }

    // MARK: Tradition length

    func testLengthFilterKeepsLinesFlaggedForThatLength() throws {
        let lines = try decode([BaniLine].self, #"[{"id":1,"len":[1,1,1,1]},{"id":2,"len":[0,0,1,1]},{"id":null,"len":[1,1,1,1]},{"id":3,"len":[0,0,0,1]}]"#)
        XCTAssertEqual(ReaderLogic.lines(lines, atLength: 0).compactMap(\.id), [1])
        XCTAssertEqual(ReaderLogic.lines(lines, atLength: 2).compactMap(\.id), [1, 2])
        XCTAssertEqual(ReaderLogic.lines(lines, atLength: 3).compactMap(\.id), [1, 2, 3])
        XCTAssertTrue(ReaderLogic.lengthVaries(lines))
    }

    func testLengthDoesNotVaryWhenEveryLineIsTheSame() throws {
        let lines = try decode([BaniLine].self, #"[{"id":1,"len":[1,1,1,1]},{"id":2,"len":[1,1,1,1]}]"#)
        XCTAssertFalse(ReaderLogic.lengthVaries(lines))
    }

    // MARK: Rows

    func testPageRowsBreakWhereAShabadStarts() throws {
        let lines = [try line(id: 1, s: "7"), try line(id: 2, s: "7"), try line(id: 3, s: "8")]
        XCTAssertEqual(ReaderLogic.items(lines).map(\.shabadBreak), [false, false, true])
    }

    func testBaniRowsMarkHeadingsAndSkipWhatDoesNotResolve() throws {
        let baniLines = try decode([BaniLine].self, #"[{"id":1,"len":[1,1,1,1],"hd":1},{"id":2,"len":[1,1,1,1],"hd":0},{"id":99,"len":[1,1,1,1]}]"#)
        let known = [1: try line(id: 1, s: "5"), 2: try line(id: 2, s: "5")]
        let items = ReaderLogic.items(baniLines) { known[$0] }
        XCTAssertEqual(items.map(\.line.id), [1, 2])
        XCTAssertEqual(items.map(\.heading), [true, false])
        XCTAssertEqual(items.map(\.id), [0, 1])
    }

    func testBaniRowsBreakWhereAParagraphChanges() throws {
        // Anand Sahib keeps one shabad ID across its pauris: the paragraph number carries the breaks.
        let baniLines = try decode([BaniLine].self, #"[{"id":1,"len":[1,1,1,1],"pg":1},{"id":2,"len":[1,1,1,1],"pg":1},{"id":3,"len":[1,1,1,1],"pg":2}]"#)
        let known = [1: try line(id: 1, s: "5"), 2: try line(id: 2, s: "5"), 3: try line(id: 3, s: "5")]
        XCTAssertEqual(ReaderLogic.items(baniLines) { known[$0] }.map(\.shabadBreak), [false, false, true])
    }

    func testLinesWithNoGurmukhiAreSkipped() throws {
        let lines = [try line(id: 1, s: "1"), try line(id: 2, g: "", s: "1"), try line(id: 3, s: "1")]
        XCTAssertEqual(ReaderLogic.items(lines).map(\.line.id), [1, 3])
        XCTAssertEqual(ReaderLogic.items(lines).map(\.id), [0, 1])
    }

    func testTranslatorKeysListOnlyWhatTheLinesHave() throws {
        let lines = [try line(id: 1, t: #"{"pu":{"ss":"S"}}"#), try line(id: 2, t: #"{"pu":{"ss":"S","ft":""}}"#)]
        XCTAssertEqual(ReaderLogic.translatorKeys(in: lines, language: "pu"), ["ss"])
        XCTAssertEqual(ReaderLogic.translatorKeys(in: lines, language: "en"), [])
    }

    func testCompositionPagesRunToTheNextStart() throws {
        let list = try decode([DasamComposition].self, #"[{"name":"Jaap Sahib","page":1},{"name":"Akal Ustat","page":11},{"name":"Hikayats","page":1394}]"#)
        XCTAssertEqual(ReaderLogic.pages(of: list[0], in: list), 1...10)
        XCTAssertEqual(ReaderLogic.pages(of: list[2], in: list), 1394...1428)
    }

    // MARK: Finding things

    func testLineIndexFindsLinesByBinarySearch() throws {
        let index = try decode(LineIndex.self, #"{"ids":[1,2,5,74212],"src":["G","G","G","D"],"page":[1,1,2,1]}"#)
        XCTAssertEqual(index.locate(5)?.page, 2)
        XCTAssertEqual(index.locate(74212)?.source, "D")
        XCTAssertNil(index.locate(3))
        XCTAssertNil(index.locate(0))
    }

    func testDasamPageBelongsToTheLastCompositionStartingOnOrBeforeIt() throws {
        let list = try decode([DasamComposition].self, #"[{"name":"Jaap Sahib","page":1},{"name":"Akal Ustat","page":11},{"name":"Bachitar Natak","page":39}]"#)
        XCTAssertEqual(ReaderLogic.composition(forPage: 10, in: list)?.name, "Jaap Sahib")
        XCTAssertEqual(ReaderLogic.composition(forPage: 11, in: list)?.name, "Akal Ustat")
        XCTAssertEqual(ReaderLogic.composition(forPage: 400, in: list)?.name, "Bachitar Natak")
    }

    func testAnAngWhereOneRaagEndsHasBoth() throws {
        let raags = try decode([Raag].self, #"[{"id":1,"g":"ਜਪ","e":"Japji Sahib","angs":[1,8]},{"id":2,"g":"ਸੋ ਦਰ","e":"So Dar","angs":[8,10]}]"#)
        XCTAssertEqual(ReaderLogic.raags(forAng: 8, in: raags).map(\.id), [1, 2])
        XCTAssertEqual(ReaderLogic.raags(forAng: 9, in: raags).map(\.id), [2])
    }
}

final class GurmukhiDisplayTests: XCTestCase {
    func testABindiBeforeAVowelSignIsDrawnAfterIt() {
        XCTAssertEqual(ReaderLogic.displayGurmukhi("ਗੁਣਂੀ"), "ਗੁਣੀਂ")
        XCTAssertEqual(ReaderLogic.displayGurmukhi("ਲਿਖਤਂੀ ਕੁਲੁ"), "ਲਿਖਤੀਂ ਕੁਲੁ")
        XCTAssertEqual(ReaderLogic.displayGurmukhi("ਤੰੂ"), "ਤੂੰ", "a tippi before dulainkar")
        XCTAssertEqual(ReaderLogic.displayGurmukhi("ਸੰਗਿ ਨਾਂਮ"), "ਸੰਗਿ ਨਾਂਮ", "already in order: unchanged")
        XCTAssertEqual(ReaderLogic.displayGurmukhi("japji"), "japji")
        // The step 9 review's cases: an iri carrier (Ang 386), an addak before a vowel sign (Tav-Prasad
        // Savaiye) and before a virama (Chaupai Sahib ॥੩੮੬॥).
        XCTAssertEqual(ReaderLogic.displayGurmukhi("ਜਾੲਂੀ"), "ਜਾਈਂ")
        XCTAssertEqual(ReaderLogic.displayGurmukhi("ਸੱੁਧ"), "ਸੁੱਧ")
        XCTAssertEqual(ReaderLogic.displayGurmukhi("ਸਤੱ੍ਰੁਨ"), "ਸਤ੍ਰੁੱਨ")
        XCTAssertEqual(ReaderLogic.displayGurmukhi("ਸਤੱ੍ਰੁਨ ॥੩੮੬॥").split(separator: " ").count, 2, "words untouched")
    }
}

final class DandaSpacingTests: XCTestCase {
    func testADandaStaysWithTheWordBeforeIt() {
        XCTAssertEqual(ReaderLogic.keepingDandasAttached("ਤਾਰਿਆ ਜੀਉ ॥"), "ਤਾਰਿਆ ਜੀਉ \u{2060}॥")
        XCTAssertEqual(ReaderLogic.keepingDandasAttached("ਸਚੁ ॥੧॥"), "ਸਚੁ \u{2060}॥\u{2060}੧॥")
        XCTAssertEqual(ReaderLogic.space(before: "ਨਾਨਕ"), " ")
        XCTAssertEqual(ReaderLogic.unbroken("॥੧॥"), "॥\u{2060}੧॥", "no break after the first danda")
        XCTAssertEqual(ReaderLogic.unbroken("ਨਾਨਕ"), "ਨਾਨਕ")
    }

    // MARK: The word being recited (#673)

    private func split(_ s: String) -> [String] { s.split(separator: " ").map(String.init) }

    func testSpokenWordsSkipDandasAndVerseNumbers() {
        // Japji Sahib's first pauri ends "ਜੇ ਲਾਇ ਰਹਾ ਲਿਵ ਤਾਰ ॥੧॥": the verse mark isn't a word.
        let g = split("ਚੁਪੈ ਚੁਪ ਨ ਹੋਵਈ ਜੇ ਲਾਇ ਰਹਾ ਲਿਵ ਤਾਰ ॥")
        XCTAssertEqual(ReaderLogic.spokenWordIndices(g, script: .gurmukhi), Array(0..<9))
        XCTAssertEqual(ReaderLogic.spokenWordIndices(split("ਸੋਚੈ ਸੋਚਿ ਨ ਹੋਵਈ ਜੇ ਸੋਚੀ ਲਖ ਵਾਰ ॥੧॥"), script: .gurmukhi).count, 8)
        XCTAssertEqual(ReaderLogic.spokenWordIndices(split("ੴ ਸਤਿ ਨਾਮੁ ॥"), script: .gurmukhi), [0, 1, 2], "ੴ is a word")
        XCTAssertEqual(ReaderLogic.spokenWordIndices(split("chupai chup na hoviee je lai rahaa liv taar ||"), script: .roman), Array(0..<9))
        XCTAssertEqual(ReaderLogic.spokenWordIndices(split("ੴ सति नामु ॥"), script: .hindi), [0, 1, 2], "the Hindi line keeps ੴ")
        XCTAssertEqual(ReaderLogic.spokenWordIndices(split("ma(n)tr ||1||"), script: .roman), [0])
        // A space before a vowel sign (BaniDB's Dasam Granth page 35) joins it to the word, as
        // scripts/word_timings.py's app_words splits it.
        XCTAssertEqual(split("ਨਾਸੇ ਸ ੁਬ੍ਰਿਤ ਸੁਬਾਸੇ").count, 3)
    }

    func testTheLitWordFindsItsPlaceInEachScript() {
        let g = split("ਸਤਿ ਨਾਮੁ ॥ ਕਰਤਾ")
        XCTAssertEqual(ReaderLogic.litWordPosition(g, script: .gurmukhi, spoken: 2, count: 3), 3, "past the danda")
        XCTAssertNil(ReaderLogic.litWordPosition(g, script: .gurmukhi, spoken: 3, count: 3), "no fourth word")
        XCTAssertNil(ReaderLogic.litWordPosition(split("aasaa mahalaa pehilaa"), script: .roman, spoken: 0, count: 2),
                     "words that don't line up with the Gurmukhi light nothing")
    }
}
