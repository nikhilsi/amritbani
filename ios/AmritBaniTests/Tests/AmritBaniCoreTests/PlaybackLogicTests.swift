import XCTest
@testable import AmritBaniCore

final class PlaybackLogicTests: XCTestCase {

    // Rows are places in the bani's full list of lines. Line 2 sits at rows 1 and 4 in the text, as
    // ੴ ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ does twice in Anand Sahib.
    private let entries = [
        TimingEntry(lineId: 1, start: 8.0, end: 17.7, passed: true, row: 0),
        TimingEntry(lineId: 2, start: 17.7, end: 18.6, passed: true, row: 1),
        TimingEntry(lineId: 3, start: 18.6, end: 21.3, passed: false, row: 2),
        TimingEntry(lineId: 4, start: 21.3, end: 25.0, passed: true, row: 3),
        TimingEntry(lineId: 2, start: 25.0, end: 26.0, passed: true, row: 4),
    ]

    private func track(_ id: Int, bani: Int, voice: Int, lengths: [String]) throws -> AudioTrack {
        let lengthsJSON = "[" + lengths.map { "\"\($0)\"" }.joined(separator: ",") + "]"
        let json = #"{"track":\#(id),"bani":\#(bani),"voice":"V\#(voice)","voice_id":\#(voice),"lengths":\#(lengthsJSON),"file":"daily/\#(id).m4a","duration":100,"bytes":1,"source":"Khalis Foundation","pass_rate":1.0}"#
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(AudioTrack.self, from: Data(json.utf8))
    }

    func testTheRowLitIsTheLastToStart() {
        XCTAssertNil(PlaybackLogic.litRow(at: 3.0, in: entries), "nothing before the first line")
        XCTAssertEqual(PlaybackLogic.litRow(at: 8.0, in: entries), 0)
        XCTAssertEqual(PlaybackLogic.litRow(at: 18.0, in: entries), 1)
        XCTAssertEqual(PlaybackLogic.litRow(at: 24.9, in: entries), 3)
        XCTAssertEqual(PlaybackLogic.litRow(at: 99.0, in: entries), 4, "the second copy of line 2, not the first")
    }

    func testAFailedLineIsNotLit() {
        XCTAssertNil(PlaybackLogic.litRow(at: 19.0, in: entries))
        XCTAssertEqual(PlaybackLogic.entryIndex(at: 19.0, in: entries), 2)
    }

    func testARowStartsAtItsOwnTimeOrTheNextTimedRow() {
        XCTAssertEqual(PlaybackLogic.startTime(fromRow: 1, in: entries), 17.7)
        XCTAssertEqual(PlaybackLogic.startTime(fromRow: 4, in: entries), 25.0, "the second copy has its own time")
        XCTAssertEqual(PlaybackLogic.startTime(fromRow: 2, in: entries), 21.3, "a failed row starts at the next timed one")
        XCTAssertNil(PlaybackLogic.startTime(fromRow: 9, in: entries))
    }

    func testTheChosenVoiceWinsWhenItHasTheLength() throws {
        let tracks = [try track(1021, bani: 21, voice: 4, lengths: ["taksal"]), try track(4021, bani: 21, voice: 10, lengths: ["sgpc"])]
        let pick = try XCTUnwrap(PlaybackLogic.track(forBani: 21, length: "taksal", preferredVoice: 4, in: tracks))
        XCTAssertEqual(pick.track.track, 1021)
        XCTAssertFalse(pick.fellBack)
    }

    func testWithNoChoiceTheDefaultVoicePlays() throws {
        let tracks = [try track(1002, bani: 2, voice: 4, lengths: ["sgpc"]), try track(4002, bani: 2, voice: 10, lengths: ["sgpc"])]
        XCTAssertEqual(PlaybackLogic.track(forBani: 2, length: "sgpc", preferredVoice: nil, in: tracks)?.track.track, 4002)
    }

    func testAVoiceWithoutTheLengthFallsBackAndSaysSo() throws {
        let tracks = [try track(1021, bani: 21, voice: 4, lengths: ["taksal"]), try track(4021, bani: 21, voice: 10, lengths: ["sgpc"])]
        let pick = try XCTUnwrap(PlaybackLogic.track(forBani: 21, length: "taksal", preferredVoice: 10, in: tracks))
        XCTAssertEqual(pick.track.track, 1021)
        XCTAssertTrue(pick.fellBack)
        XCTAssertNil(PlaybackLogic.track(forBani: 21, length: "buddhaDal", preferredVoice: 10, in: tracks), "no recording at this length")
    }

    func testWithNoChoiceTheFallbackIsStillNamed() throws {
        // Spec 3.6's own case: a fresh install at Taksal length plays Rehras by Bhai Jarnail Singh, and says so.
        let tracks = [try track(1021, bani: 21, voice: 4, lengths: ["taksal"]), try track(4021, bani: 21, voice: 10, lengths: ["sgpc"])]
        let pick = try XCTUnwrap(PlaybackLogic.track(forBani: 21, length: "taksal", preferredVoice: nil, in: tracks))
        XCTAssertEqual(pick.track.track, 1021)
        XCTAssertTrue(pick.fellBack)
        // A bani the default voice never recites has nothing to fall back from.
        let only = [try track(1009, bani: 9, voice: 4, lengths: ["taksal"])]
        XCTAssertFalse(try XCTUnwrap(PlaybackLogic.track(forBani: 9, length: "taksal", preferredVoice: nil, in: only)).fellBack)
    }

    func testTheSameRecordingResumesByTime() {
        let place = Place(track: 7, seconds: 42.5, lineId: 4, row: 3)
        XCTAssertEqual(PlaybackLogic.resumeTime(place: place, track: 7, entries: entries), 42.5)
    }

    func testAnotherRecordingResumesByRowOrTheNextRowItTimes() {
        XCTAssertEqual(PlaybackLogic.resumeTime(place: Place(track: 7, seconds: 42.5, lineId: 4, row: 3), track: 8, entries: entries), 21.3)
        // The saved row isn't recited at the new length (or failed): the next row the new recording times.
        XCTAssertEqual(PlaybackLogic.resumeTime(place: Place(track: 7, seconds: 5, lineId: 3, row: 2), track: 8, entries: entries), 21.3)
        XCTAssertEqual(PlaybackLogic.resumeTime(place: Place(track: 7, seconds: 5, lineId: nil, row: nil), track: 8, entries: entries), 0)
    }
}

final class StepAndSetTests: XCTestCase {

    private let entries = [
        TimingEntry(lineId: 1, start: 8.0, end: 17.7, passed: true, row: 0),
        TimingEntry(lineId: 2, start: 17.7, end: 18.6, passed: true, row: 1),
        TimingEntry(lineId: 3, start: 18.6, end: 21.3, passed: false, row: 2),
        TimingEntry(lineId: 4, start: 21.3, end: 25.0, passed: true, row: 3),
    ]

    func testNextGoesToTheNextLitLine() {
        XCTAssertEqual(PlaybackLogic.nextLineStart(after: 3.0, in: entries), 8.0, "before the first line, Next is the first")
        XCTAssertEqual(PlaybackLogic.nextLineStart(after: 17.8, in: entries), 21.3, "a failed line is skipped")
        XCTAssertNil(PlaybackLogic.nextLineStart(after: 22.0, in: entries), "the last line: a set steps to its next bani")
    }

    func testPreviousRestartsTheLineOrGoesBackOne() {
        XCTAssertEqual(PlaybackLogic.previousLineStart(before: 13.0, in: entries), 8.0, "well into a line: back to its start")
        XCTAssertEqual(PlaybackLogic.previousLineStart(before: 22.0, in: entries), 17.7, "just after a start: the lit line before")
        XCTAssertNil(PlaybackLogic.previousLineStart(before: 8.5, in: entries), "the first line: a set steps back a bani")
        XCTAssertNil(PlaybackLogic.previousLineStart(before: 3.0, in: entries))
    }

    private func track(_ id: Int, bani: Int, voice: Int, lengths: [String]) throws -> AudioTrack {
        let lengthsJSON = "[" + lengths.map { "\"\($0)\"" }.joined(separator: ",") + "]"
        let json = #"{"track":\#(id),"bani":\#(bani),"voice":"V","voice_id":\#(voice),"lengths":\#(lengthsJSON),"file":"daily/\#(id).m4a","duration":1,"bytes":1,"source":"Khalis Foundation","pass_rate":1.0}"#
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(AudioTrack.self, from: Data(json.utf8))
    }

    func testASetPlaysEachBaniInOrderWithItsVoice() throws {
        let tracks = [try track(4002, bani: 2, voice: 10, lengths: ["sgpc"]), try track(1002, bani: 2, voice: 4, lengths: ["sgpc"]),
                      try track(4004, bani: 4, voice: 10, lengths: ["sgpc"]), try track(4009, bani: 9, voice: 10, lengths: ["sgpc"])]
        let list = PlaybackLogic.playlist(banis: [2, 4, 9, 36], length: "sgpc", voices: [2: 4], in: tracks)
        XCTAssertEqual(list.map(\.track), [1002, 4004, 4009], "Japji in the chosen voice; Dukh Bhanjani has no recording")
        XCTAssertEqual(PlaybackLogic.voices(forBani: 2, length: "sgpc", in: tracks).map(\.voiceId), [4, 10])
    }

    func testASetContinuesAtItsSavedBani() {
        let c = PlaybackLogic.continueIndex(savedBani: 4, setBanis: [2, 4, 6], playlistBanis: [2, 4, 6])
        XCTAssertEqual(c?.index, 1)
        XCTAssertEqual(c?.fromPlace, true)
    }

    func testASavedBaniWithNoRecordingAtThisLengthContinuesAtTheNextOne() {
        // Chaupai (9) has no recording at this length: Continue starts the bani after it, from its top.
        let c = PlaybackLogic.continueIndex(savedBani: 9, setBanis: [2, 9, 10], playlistBanis: [2, 10])
        XCTAssertEqual(c?.index, 1)
        XCTAssertEqual(c?.fromPlace, false)
        XCTAssertNil(PlaybackLogic.continueIndex(savedBani: 10, setBanis: [2, 9, 10], playlistBanis: [2, 9]), "nothing after it")
    }

    // MARK: The word being recited (#673)

    func testTheWordLitIsTheLastToStart() {
        let e = TimingEntry(lineId: 1, start: 10.0, end: 14.0, passed: true, row: 0, wordStarts: [10.0, 10.8, 11.5, 13.0])
        XCTAssertEqual(PlaybackLogic.wordIndex(at: 10.0, in: e), 0, "the first word lights with the line")
        XCTAssertEqual(PlaybackLogic.wordIndex(at: 10.79, in: e), 0)
        XCTAssertEqual(PlaybackLogic.wordIndex(at: 10.8, in: e), 1)
        XCTAssertEqual(PlaybackLogic.wordIndex(at: 12.9, in: e), 2)
        XCTAssertEqual(PlaybackLogic.wordIndex(at: 13.9, in: e), 3, "the last word stays lit to the line's end")
        XCTAssertEqual(PlaybackLogic.wordIndex(at: 9.0, in: e), 0, "before the line, the caller has no entry; the first word is the floor")
    }

    func testNoWordWithoutWordTimesOrOnADarkLine() {
        XCTAssertNil(PlaybackLogic.wordIndex(at: 9.0, in: entries[0]), "a row with no word times lights as a whole line")
        let dark = TimingEntry(lineId: 3, start: 18.6, end: 21.3, passed: false, row: 2, wordStarts: [18.6, 19.5])
        XCTAssertNil(PlaybackLogic.wordIndex(at: 19.6, in: dark))
    }

    func testRowsDecodeWithAndWithoutWordTimes() throws {
        let json = #"{"track":1,"lines":[[1,2.0,5.0,0,0,2.6,3.1],[2,5.0,7.0,0,1],[3,7.0,9.0,1,2]]}"#
        let entries = try JSONDecoder().decode(TrackTiming.self, from: Data(json.utf8)).entries
        XCTAssertEqual(entries.map(\.wordStarts), [[2.0, 2.6, 3.1], [], []])
        XCTAssertEqual(entries.map(\.row), [0, 1, 2], "the first five values read as before")
    }

    /// "Continue from" at a shorter length: the saved line if it shows, else the next one that does.
    func testContinueRow() {
        XCTAssertEqual(PlaybackLogic.continueRow(saved: 12, shown: [1, 12, 40]), 12)
        XCTAssertEqual(PlaybackLogic.continueRow(saved: 13, shown: [1, 12, 40]), 40)
        XCTAssertNil(PlaybackLogic.continueRow(saved: 41, shown: [1, 12, 40]))
    }
}
