import XCTest
@testable import AmritBaniCore

final class PlaybackLogicTests: XCTestCase {

    private let entries = [
        TimingEntry(lineId: 1, start: 8.0, end: 17.7, passed: true),
        TimingEntry(lineId: 2, start: 17.7, end: 18.6, passed: true),
        TimingEntry(lineId: 3, start: 18.6, end: 21.3, passed: false),
        TimingEntry(lineId: 4, start: 21.3, end: 25.0, passed: true),
        TimingEntry(lineId: 2, start: 25.0, end: 26.0, passed: true),    // the reciter repeats line 2
    ]

    private func track(_ id: Int, bani: Int, voice: Int, lengths: [String]) throws -> AudioTrack {
        let lengthsJSON = "[" + lengths.map { "\"\($0)\"" }.joined(separator: ",") + "]"
        let json = #"{"track":\#(id),"bani":\#(bani),"voice":"V\#(voice)","voice_id":\#(voice),"lengths":\#(lengthsJSON),"file":"daily/\#(id).m4a","duration":100,"bytes":1,"source":"Khalis Foundation","pass_rate":1.0}"#
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(AudioTrack.self, from: Data(json.utf8))
    }

    func testTheLineLitIsTheLastToStart() {
        XCTAssertNil(PlaybackLogic.litLine(at: 3.0, in: entries), "nothing before the first line")
        XCTAssertEqual(PlaybackLogic.litLine(at: 8.0, in: entries), 1)
        XCTAssertEqual(PlaybackLogic.litLine(at: 18.0, in: entries), 2)
        XCTAssertEqual(PlaybackLogic.litLine(at: 24.9, in: entries), 4)
        XCTAssertEqual(PlaybackLogic.litLine(at: 99.0, in: entries), 2, "after the last entry starts, it stays lit")
    }

    func testAFailedLineIsNotLit() {
        XCTAssertNil(PlaybackLogic.litLine(at: 19.0, in: entries))
        XCTAssertEqual(PlaybackLogic.entryIndex(at: 19.0, in: entries), 2)
    }

    func testALineStartsAtItsFirstPassedOccurrence() {
        XCTAssertEqual(PlaybackLogic.start(ofLine: 2, in: entries), 17.7)
        XCTAssertNil(PlaybackLogic.start(ofLine: 3, in: entries), "a failed line has no start to jump to")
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

    func testTheSameRecordingResumesByTime() {
        let place = Place(track: 7, seconds: 42.5, lineId: 4)
        XCTAssertEqual(PlaybackLogic.resumeTime(place: place, track: 7, entries: entries, lineOrder: [1, 2, 3, 4]), 42.5)
    }

    func testAnotherRecordingResumesByLineOrTheNextLineItTimes() {
        XCTAssertEqual(PlaybackLogic.resumeTime(place: Place(track: 7, seconds: 42.5, lineId: 4), track: 8, entries: entries, lineOrder: [1, 2, 3, 4]), 21.3)
        // Line 3 failed in the new recording: the next line in the bani that it times is 4.
        XCTAssertEqual(PlaybackLogic.resumeTime(place: Place(track: 7, seconds: 5, lineId: 3), track: 8, entries: entries, lineOrder: [1, 2, 3, 4]), 21.3)
    }
}
