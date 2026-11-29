import XCTest
@testable import AmritBaniCore

/// Whole-book playback rules (spec 3.3, 3.4, step 8) on a small book: two recordings, page 2 split
/// between them, and page 3 starting a line early because its first line is dark.
final class BookLogicTests: XCTestCase {

    private func book(key: String = "sggs-dgs", voiceId: Int = 101, tracks: (Int, Int) = (50001, 50002)) throws -> BookAudio {
        let json = """
        {"key":"\(key)","source":"G","voice":"V","voice_id":\(voiceId),
         "recordings":[
          {"track":\(tracks.0),"file":"books/\(key)/\(tracks.0).m4a","source":"archive.org","duration":600,"bytes":10,"first_line":0,"last_line":39,"pages":[1,2],"pass_rate":0.9},
          {"track":\(tracks.1),"file":"books/\(key)/\(tracks.1).m4a","source":"archive.org","duration":600,"bytes":10,"first_line":40,"last_line":79,"pages":[2,3],"pass_rate":0.8}],
         "page_starts":{"1":[\(tracks.0),3.5,0],"2":[\(tracks.0),300,0],"3":[\(tracks.1),250,1]}}
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(BookAudio.self, from: Data(json.utf8))
    }

    private let second = [
        TimingEntry(lineId: 1040, start: 1.0, end: 5.0, passed: true, row: 40),
        TimingEntry(lineId: 1041, start: 5.0, end: 9.0, passed: false, row: 41),
        TimingEntry(lineId: 1042, start: 9.0, end: 14.0, passed: true, row: 42),
    ]

    func testAPageStartsInTheRecordingThatHoldsIt() throws {
        let b = try book()
        XCTAssertEqual(PlaybackLogic.start(ofPage: 1, in: b)?.index, 0)
        XCTAssertEqual(PlaybackLogic.start(ofPage: 3, in: b)?.index, 1)
        XCTAssertEqual(PlaybackLogic.start(ofPage: 3, in: b)?.seconds, 250)
        XCTAssertNil(PlaybackLogic.start(ofPage: 9, in: b))
    }

    func testASplitPageIsInBothRecordings() throws {
        let b = try book()
        XCTAssertEqual(PlaybackLogic.recordings(coveringPage: 2, in: b), [0, 1])
        XCTAssertEqual(PlaybackLogic.recordings(coveringPage: 1, in: b), [0])
        XCTAssertEqual(PlaybackLogic.recording(holdingRow: 40, in: b), 1)
        XCTAssertNil(PlaybackLogic.recording(holdingRow: 80, in: b))
    }

    func testTheSameVoiceResumesByTimeAnotherByRow() throws {
        let b = try book()
        let place = Place(track: 50002, seconds: 7.5, lineId: 1041, row: 41)
        XCTAssertEqual(PlaybackLogic.resume(place: place, in: b, entries: { _ in [] })?.seconds, 7.5)
        // Another voice: its recording that recites row 41, at the next row it times (41 is dark there).
        let other = try book(key: "sggs-sethi", voiceId: 102, tracks: (70001, 70002))
        let r = PlaybackLogic.resume(place: place, in: other, entries: { $0 == 70002 ? self.second : [] })
        XCTAssertEqual(r?.index, 1)
        XCTAssertEqual(r?.seconds, 9.0)
    }

    func testABookPlaceIsKeptPerBookNotPerVoice() {
        XCTAssertEqual(PlaybackLogic.bookKey(source: "G"), "book.G")
    }
}
