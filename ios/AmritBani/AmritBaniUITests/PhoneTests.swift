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
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow"]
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

    /// Siri takes the microphone in the middle, as a call does: the recording waits, paused, and Resume goes on.
    func testAnInterruption() {
        launch()
        findTheKirtan()
        app.buttons["listen.record.likely"].tap()
        XCTAssertTrue(clock.waitForExistence(timeout: 5))
        sleep(8)
        XCUIDevice.shared.siriService.activate(voiceRecognitionText: "What time is it")
        sleep(6)
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        let resume = app.buttons["Resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 10), "paused by the interruption, nothing lost")
        let paused = seconds
        XCTAssertGreaterThan(paused, 10)
        keep("Paused")
        resume.tap()
        sleep(8)
        XCTAssertGreaterThanOrEqual(seconds - paused, 6, "and it goes on")
        finishAndSave()
        waitForTheLines()
        keep("Saved")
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
