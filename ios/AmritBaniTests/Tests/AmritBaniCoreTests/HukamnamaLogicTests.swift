import XCTest
@testable import AmritBaniCore

/// When the app asks for the Hukamnama, and what it says about an older one. The day is Amritsar's, 5.5 hours
/// ahead of UTC.
final class HukamnamaLogicTests: XCTestCase {
    private func at(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }
    private func ask(_ now: String, lastTry: String?, failed: Bool = false, has: Bool = true, todays: Bool = false) -> Bool {
        HukamnamaLogic.shouldAsk(now: at(now), lastTry: lastTry.map(at), lastFailed: failed, hasOne: has, hasTodays: todays)
    }

    func testTodaysIsntAskedForAgain() {
        XCTAssertFalse(ask("2026-12-28T10:00:00Z", lastTry: nil, todays: true))
    }

    func testAsksAtOnceTheFirstTimeAndWithNothingToShow() {
        XCTAssertTrue(ask("2026-12-28T10:00:00Z", lastTry: nil))
        XCTAssertTrue(ask("2026-12-28T10:00:05Z", lastTry: "2026-12-28T10:00:00Z", has: false))
    }

    func testWaitsHalfAnHourWhenTodaysIsntOut() {
        XCTAssertFalse(ask("2026-12-28T00:20:00Z", lastTry: "2026-12-28T00:00:00Z"))
        XCTAssertTrue(ask("2026-12-28T00:31:00Z", lastTry: "2026-12-28T00:00:00Z"))
    }

    /// Midnight in Amritsar is 18:30 UTC: ten minutes after a try, but a new day.
    func testANewDayInAmritsarAsksAtOnce() {
        XCTAssertTrue(ask("2026-12-28T18:35:00Z", lastTry: "2026-12-28T18:25:00Z"))
    }

    func testAFailedTryWaitsAMinuteNotHalfAnHour() {
        XCTAssertFalse(ask("2026-12-28T10:00:30Z", lastTry: "2026-12-28T10:00:00Z", failed: true))
        XCTAssertTrue(ask("2026-12-28T10:01:30Z", lastTry: "2026-12-28T10:00:00Z", failed: true))
    }

    /// "Hasn't been posted" only once BaniDB has said so today.
    func testTheNote() {
        let now = at("2026-12-28T18:35:00Z")        // December 29 in Amritsar
        XCTAssertNil(HukamnamaLogic.note(isTodays: true, lastFailed: true, lastAnswer: nil, now: now))
        XCTAssertNil(HukamnamaLogic.note(isTodays: false, lastFailed: false, lastAnswer: nil, now: now))
        XCTAssertNil(HukamnamaLogic.note(isTodays: false, lastFailed: false, lastAnswer: at("2026-12-28T18:25:00Z"), now: now))
        XCTAssertEqual(HukamnamaLogic.note(isTodays: false, lastFailed: false, lastAnswer: at("2026-12-28T18:32:00Z"), now: now), .notPostedYet)
        XCTAssertEqual(HukamnamaLogic.note(isTodays: false, lastFailed: true, lastAnswer: at("2026-12-28T18:32:00Z"), now: now), .offline)
    }
}
