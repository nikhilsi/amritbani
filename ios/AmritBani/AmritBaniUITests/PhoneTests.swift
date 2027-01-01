import AVFoundation
import XCTest

/// Recording a shabad on a real iPhone (#804), through its microphone, with kirtan playing from the Mac beside it:
/// scripts/phone-recording-tests.sh plays it and runs these. They need a person for nothing but an unlocked phone.
/// Skipped on a Simulator, whose walk-throughs hear a file instead. Nothing is typed: on iOS 27 devices typing drops
/// letters (FB24932647). The test copy of the app keeps its own recordings, apart from the App Store's.
final class PhoneTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        #if targetEnvironment(simulator)
        throw XCTSkip("Needs a real iPhone and its microphone.")
        #endif
    }

    override func tearDown() { app?.terminate() }

    private func launch(_ arguments: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-hasSeenOnboarding", "YES", "-followAlong", "YES"] + arguments
        app.launch()
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private var clock: XCUIElement { app.staticTexts["record.clock"] }
    private var seconds: Int { clock.label.split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 } }
    private var litLines: XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'gurbani.line' AND selected == true"))
    }

    /// iOS's own question about the microphone, the first time.
    private func allowMicrophone() {
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 4) { allow.tap() }
    }

    /// Find by listening, until the kirtan from the Mac is the likely one.
    private func findTheKirtan() {
        let row = app.buttons["home.findByListening"]
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        row.tap()
        let download = app.buttons["Download"]
        if download.waitForExistence(timeout: 4) { download.tap() }
        let listening = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Listening.'")).firstMatch
        for _ in 0..<60 where !listening.exists { allowMicrophone() }
        XCTAssertTrue(app.buttons["listen.record.likely"].waitForExistence(timeout: 110), "the kirtan in the room is found")
    }

    private func finishAndSave() {
        app.buttons["Finish"].tap()
        let save = app.buttons["record.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10), "it's saved, and asks for a name")
        keep("Name")
        save.tap()
    }

    private func waitForTheLines() {
        let getting = app.staticTexts.matching(NSPredicate(format: "label == 'Getting the lines ready'"))
        let gone = expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: getting)
        XCTAssertEqual(XCTWaiter().wait(for: [gone], timeout: 120), .completed, "the lines are ready")
    }

    /// Kirtan in the room is found and recorded, the recording goes on while another app is in front, and its lines
    /// light as it plays.
    func testKirtanInTheRoom() {
        launch(["-ABClearRecordings"])
        findTheKirtan()
        keep("Found")
        app.buttons["listen.record.likely"].tap()
        XCTAssertTrue(clock.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(seconds, 8, "with what was heard before the tap")
        sleep(20)
        let before = seconds
        XCUIDevice.shared.press(.home)
        sleep(12)
        app.activate()
        XCTAssertTrue(clock.waitForExistence(timeout: 10), "still recording")
        XCTAssertGreaterThanOrEqual(seconds - before, 10, "it went on with another app in front")
        keep("Recording")
        sleep(20)
        finishAndSave()
        waitForTheLines()
        app.buttons["player.play"].tap()
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 40), "a line lights")
        keep("Playing")
    }

    /// Another app takes over the sound in the middle, as a call does: the recording waits, paused, and Resume goes on.
    /// The other app is this test's own runner, brought to the front to play. Siri given its question by the
    /// test doesn't do it: the recording goes on under the answer (iOS 27.3, Dec 31).
    func testAnInterruption() throws {
        launch()
        findTheKirtan()
        app.buttons["listen.record.likely"].tap()
        XCTAssertTrue(clock.waitForExistence(timeout: 5))
        sleep(8)
        try interruptAndResume()
        finishAndSave()
        waitForTheLines()
        keep("Saved")
    }

    /// The same for a recording started from a page.
    func testAnInterruptionFromAPage() throws {
        launch(["-ABOpen", "line:8655", "-ABRecord"])
        let start = app.buttons["Start"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()
        allowMicrophone()
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        sleep(8)
        try interruptAndResume()
        finishAndSave()
    }

    /// The microphone changes in the middle, as when EarPods go in: the recording goes on by itself.
    func testTheMicrophoneChanging() {
        launch(["-ABOpen", "line:8655", "-ABRecord", "-ABChangeMicrophone"])
        let start = app.buttons["Start"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()
        allowMicrophone()
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        sleep(20)
        XCTAssertTrue(app.buttons["Pause"].exists, "still recording")
        XCTAssertGreaterThanOrEqual(seconds, 18)
        keep("After the change")
        finishAndSave()
    }

    private func interruptAndResume() throws {
        let before = seconds
        XCUIApplication(bundleIdentifier: try XCTUnwrap(Bundle.main.bundleIdentifier)).activate()
        sleep(2)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback)
        try session.setActive(true)
        sleep(6)
        try session.setActive(false, options: .notifyOthersOnDeactivation)
        app.activate()
        let resume = app.buttons["Resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 10), "paused by the interruption")
        let paused = seconds
        XCTAssertGreaterThanOrEqual(paused, before, "nothing lost")
        XCTAssertLessThan(paused, before + 7, "and it didn't count on while the other app had the sound")
        keep("Paused")
        resume.tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 12), "iOS gives the microphone back")
        sleep(8)
        XCTAssertGreaterThanOrEqual(seconds - paused, 6, "and it goes on, from where it was")
    }

    /// From a page with Start, and iOS closing the app in the middle of it: saved at the next launch.
    func testFromAPageAndClosedInTheMiddle() {
        launch(["-ABOpen", "line:8655", "-ABRecord"])
        let start = app.buttons["Start"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()
        allowMicrophone()
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        sleep(25)
        XCTAssertGreaterThanOrEqual(seconds, 20)
        keep("Recording from a page")
        finishAndSave()
        XCTAssertTrue(app.buttons["player.play"].waitForExistence(timeout: 10), "back on the page")
        app.terminate()

        launch(["-ABOpen", "line:8655", "-ABRecord"])
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()
        XCTAssertTrue(clock.waitForExistence(timeout: 8))
        sleep(20)
        app.terminate()                     // killed, as iOS does it
        launch(["-ABOpen", "recordings"])
        let rows = app.buttons.matching(identifier: "recordings.row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 20))
        sleep(3)
        XCTAssertGreaterThanOrEqual(rows.matching(NSPredicate(format: "label CONTAINS 'Shabad, '")).count, 2, "the one cut off is there beside the finished one")
        keep("Both saved")
    }
}
