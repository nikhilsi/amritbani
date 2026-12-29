import XCTest
@testable import AmritBaniCore

/// Settings, Downloads: what a row's line counts, and how often a wrong answer is tried again.
final class DownloadProgressTests: XCTestCase {
    private let book = [(track: 1, bytes: 100), (track: 2, bytes: 50), (track: 3, bytes: 50)]

    func testCountsBytesStillArriving() {
        XCTAssertEqual(DownloadProgress.bytes(of: book, stored: [], received: [1: 30, 2: 10], shown: 0), 40)
        XCTAssertEqual(DownloadProgress.bytes(of: book, stored: [2], received: [1: 30], shown: 0), 80)
    }

    /// A file on the phone counts once, in full, whatever its last report said.
    func testAFileOnThePhoneCountsOnce() {
        XCTAssertEqual(DownloadProgress.bytes(of: book, stored: [1], received: [1: 60], shown: 0), 100)
    }

    func testNeverPastAFilesSizeOrTheTotal() {
        XCTAssertEqual(DownloadProgress.bytes(of: book, stored: [], received: [2: 90], shown: 0), 50)
        XCTAssertEqual(DownloadProgress.bytes(of: book, stored: [1, 2, 3], received: [:], shown: 500), 200)
    }

    /// A file that failed its check is fetched again: the line holds rather than going back.
    func testTheLineNeverGoesBack() {
        XCTAssertEqual(DownloadProgress.bytes(of: book, stored: [], received: [1: 10], shown: 120), 120)
    }

    /// Another row's recording isn't this row's.
    func testOtherTracksDontCount() {
        XCTAssertEqual(DownloadProgress.bytes(of: book, stored: [9], received: [8: 40], shown: 0), 0)
    }

    /// The session's listing, asked for during call 5: a task that call recorded meanwhile isn't in it and stays;
    /// older ones not listed any more go; ended and stopped ones don't come back.
    func testTheListingKeepsWhatWasMadeSince() {
        let running = DownloadProgress.running(ours: [1: (10, 100, 3), 2: (20, 100, 5)],
                                               listed: [(3, 30, 100), (4, 40, 100), (5, 50, 100)],
                                               asked: 4, ended: [4], starting: [50])
        XCTAssertEqual(Set(running.keys), [2, 3], "2 made since, 3 listed; 1 gone, 4 ended, 5 is being made again")
        XCTAssertEqual(running[2]?.call, 5)
    }

    func testACallStillMakingItsTasksIsntInTheListing() {
        XCTAssertEqual(DownloadProgress.asked(calls: 5, making: []), 5)
        XCTAssertEqual(DownloadProgress.asked(calls: 5, making: [5, 5]), 4)
        XCTAssertEqual(DownloadProgress.asked(calls: 6, making: [6, 4]), 3)
    }

    /// Stop, then Download at once: the stopped tasks go, the new ones stay.
    func testStopCancelsTheOldTasksAndLeavesNewOnes() {
        XCTAssertTrue(DownloadProgress.stops(task: 1, track: 10, ended: [1], running: [], starting: [10]), "stopped, and asked for again since")
        XCTAssertFalse(DownloadProgress.stops(task: 2, track: 10, ended: [1], running: [2], starting: []), "the new call's task")
        XCTAssertFalse(DownloadProgress.stops(task: 3, track: 10, ended: [1], running: [], starting: [10]), "one of the new call's, not recorded yet")
        XCTAssertTrue(DownloadProgress.stops(task: 4, track: 10, ended: [], running: [], starting: []), "left from an earlier run")
    }

    func testThreeTriesInAll() {
        XCTAssertEqual(DownloadProgress.nextTry(after: nil), 2)
        XCTAssertEqual(DownloadProgress.nextTry(after: 2), 3)
        XCTAssertNil(DownloadProgress.nextTry(after: 3))
    }

    func testWaitsLongerEachTry() {
        XCTAssertEqual(DownloadProgress.delay(beforeTry: 2), 5)
        XCTAssertEqual(DownloadProgress.delay(beforeTry: 3), 30)
    }
}
