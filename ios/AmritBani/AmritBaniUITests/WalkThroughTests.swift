import XCTest

/// Walk-through tests (#714, docs/testing/test-plan.md): they drive the app the way a person does, on the
/// Simulator or a paired iPhone, and keep a screenshot of each step in the result bundle. They use the app's
/// debug launch arguments, so they run against the Debug build.
final class WalkThroughTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        app?.terminate()            // no paath left playing on the Mac or the phone
    }

    // MARK: Helpers

    /// Launches past the welcome screens, with any extra launch arguments.
    private func launch(_ arguments: [String] = [], language: String? = nil) {
        app = XCUIApplication()
        app.launchArguments = ["-hasSeenOnboarding", "YES"] + arguments
        if let language {
            app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", "\(language)_IN"]
        }
        app.launch()
    }

    /// On the Simulator, play the daily banis from the repo's own copies (data/raw/audio/khalis, the same files
    /// as audio.amritbani.app's daily/ folder; 4002, the default voice's Japji Sahib, checked by its checksum on
    /// Dec 5), so a slow network can't fail a walk-through (ios-testing card). A device streams as usual, and so
    /// does a copy of the repo without data/raw (it isn't in git; the backup repo holds it).
    private func localAudio() throws -> [String] {
        #if targetEnvironment(simulator)
        let source = repoRoot.appendingPathComponent("data/raw/audio/khalis")
        guard FileManager.default.fileExists(atPath: source.appendingPathComponent("4002.m4a").path) else { return [] }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amritbani-audio", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: folder.appendingPathComponent("daily"), withDestinationURL: source)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return ["-ABBaseURL", folder.absoluteString]
        #else
        return []
        #endif
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Lines that are lit (or marked as playing): each line has the test name "gurbani.line", and the lit one
    /// carries the selected trait.
    private var litLines: XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'gurbani.line' AND selected == true"))
    }

    private func waitUntilGone(_ query: XCUIElementQuery, timeout: TimeInterval) -> Bool {
        let gone = expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: query)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    /// The repo's root, from this file's place in it, for test recordings on the Mac.
    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    // MARK: 1. Follow (#712)

    /// Follow on lights the recited line; off lights nothing; on again lights it and brings it into view.
    func testFollowOffStopsTheHighlight() throws {
        launch(["-ABOpen", "bani:2", "-ABPlay", "125"] + (try localAudio()))
        let follow = app.buttons["player.follow"]
        XCTAssertTrue(follow.waitForExistence(timeout: 20), "the player shows Follow")
        if (follow.value as? String) == "Off" { follow.tap() }
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 30), "a line is lit while Japji Sahib plays")
        keep("1 Follow on")

        follow.tap()
        XCTAssertEqual(follow.value as? String, "Off")
        XCTAssertTrue(waitUntilGone(litLines, timeout: 5), "with Follow off, no line is lit")
        keep("2 Follow off")

        follow.tap()
        let lit = litLines.firstMatch
        XCTAssertTrue(lit.waitForExistence(timeout: 10), "with Follow on again, a line is lit")
        XCTAssertTrue(lit.isHittable, "turning Follow on brings the recited line into view")
        keep("3 Follow on again")
    }

    // MARK: 1b. Leaving Home with search open

    /// With search open on Home, going anywhere but a result and then home again leaves search closed, with no
    /// keyboard. iOS turned search back on, empty, after the house, when the keyboard was still up as the screen
    /// changed (found in ShirdiVani's copy of Home, Dec 5). On an iPhone with the keyboard up, the rows near the
    /// top are the ones a person can reach, so the test uses the Hukamnama row.
    func testSearchClosesWhenLeavingHome() throws {
        launch()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 20))
        let hukamnama = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Hukamnama'")).firstMatch
        guard hukamnama.waitForExistence(timeout: 15) else {
            throw XCTSkip("Today's Hukamnama comes from the internet, and it didn't load")
        }
        let doors: [(String, XCUIElement)] = [("the Hukamnama row", hukamnama)]
        for (name, door) in doors {
            search.tap()
            XCTAssertTrue(waitForFocus(search, true), "search opens")
            XCTAssertTrue(door.waitForExistence(timeout: 5), "\(name) is there while searching")
            door.tap()
            let home = app.navigationBars.buttons["Home"]
            XCTAssertTrue(home.waitForExistence(timeout: 10), "\(name) opened")
            home.tap()
            XCTAssertTrue(app.buttons["home.findByListening"].waitForExistence(timeout: 10), "back home from \(name)")
            sleep(1)
            XCTAssertFalse(hasFocus(app.searchFields.firstMatch), "after \(name) and the house, search stays closed")
            keep("Home after \(name)")
        }
    }

    private func hasFocus(_ element: XCUIElement) -> Bool {
        (element.value(forKey: "hasKeyboardFocus") as? Bool) ?? false
    }

    private func waitForFocus(_ element: XCUIElement, _ focused: Bool) -> Bool {
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            if hasFocus(element) == focused { return true }
            usleep(200_000)
        }
        return false
    }

    // MARK: 2. Find by listening (#689, #711)

    /// From the Home row, a known kirtan recording (Thir Ghar Baiso, Ang 201) is found and marked Likely, and
    /// tapping it opens the ang. Simulator only: the recording is read from the Mac.
    func testFindByListeningFindsAKnownKirtan() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("The test recording is on the Mac; this one runs on the Simulator.")
        #endif
        let recording = repoRoot.appendingPathComponent("data/raw/kirtan-youtube/iPmq5zZn4g8.wav")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: recording.path),
                          "Needs data/raw/kirtan-youtube (scripts/trials/2026-12-01-kirtan/youtube.py)")
        launch(["-ABListenFile", recording.path])
        let row = app.buttons["home.findByListening"]
        XCTAssertTrue(row.waitForExistence(timeout: 20), "Home has the Find by listening row")
        row.tap()
        let download = app.buttons["Download"]
        if download.waitForExistence(timeout: 3) { download.tap() }    // a Simulator without the model yet
        let likely = app.buttons["listen.result.likely"]
        XCTAssertTrue(likely.waitForExistence(timeout: 180), "a shabad is marked Likely")
        keep("1 Likely")
        XCTAssertTrue(likely.label.contains("201"), "the Likely shabad is on Ang 201, not: \(likely.label)")
        likely.tap()
        XCTAssertTrue(app.staticTexts["Ang 201"].waitForExistence(timeout: 10), "the result opens Ang 201")
        keep("2 Ang 201")
    }

    // MARK: 3. Search

    /// First letters "ssnh" finds Sochai soch na hoviee on Ang 1, and the result opens the ang.
    /// Simulator only for now: typing drops letters on iOS 27 devices (Apple FB24932647).
    func testSearchByFirstLettersFindsAng1() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Typing on an iOS 27 device drops letters (FB24932647).")
        #endif
        launch(["-searchMode", "firstLetters"])
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20), "Home has the search field")
        field.tap()
        XCTAssertTrue(app.buttons["search.listen"].waitForExistence(timeout: 5), "the search choices box shows")
        field.typeText("ssnh")
        let ang1 = app.staticTexts["Ang 1"].firstMatch
        XCTAssertTrue(ang1.waitForExistence(timeout: 15), "a result on Ang 1 shows")
        keep("1 Results")
        app.buttons.containing(NSPredicate(format: "label CONTAINS 'sochai soch'")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars.staticTexts["Ang 1"].waitForExistence(timeout: 10)
                      || app.staticTexts["Ang 1"].waitForExistence(timeout: 1), "the result opens Ang 1")
        keep("2 Ang 1")
    }

    // MARK: 4. Punjabi and Hindi

    /// Home, Japji Sahib and Settings in Punjabi and Hindi, with a screenshot of each. The Home row's words
    /// are in the app's language.
    func testPunjabiAndHindi() {
        for (language, findWords) in [("pa", "ਸੁਣ ਕੇ ਲੱਭੋ"), ("hi", "सुनकर खोजें")] {
            launch(language: language)
            let row = app.buttons["home.findByListening"]
            XCTAssertTrue(row.waitForExistence(timeout: 20), "\(language): Home has the Find by listening row")
            XCTAssertTrue(row.label.contains(findWords), "\(language): the row reads \(findWords), not: \(row.label)")
            keep("\(language) Home")
            app.terminate()
            launch(["-ABOpen", "bani:2"], language: language)
            XCTAssertTrue(app.descendants(matching: .any)["gurbani.line"].firstMatch.waitForExistence(timeout: 20))
            keep("\(language) Japji Sahib")
            app.terminate()
            launch(["-ABOpen", "settings"], language: language)
            sleep(2)
            keep("\(language) Settings")
            app.terminate()
        }
    }

    // MARK: 5. Apple's accessibility audit

    /// Runs Apple's accessibility audit on Home, Japji Sahib, Settings and Find by listening, in each of the
    /// four themes, and lists every issue it finds that isn't expected (below). It fails when there are any,
    /// so the list shows in the results.
    func testAccessibilityAudit() throws {
        var issues: [String] = []
        for theme in ["sattva", "parchment", "dusk", "lotus"] {
            func audit(_ screen: String) throws {
                keep("Audit \(theme) \(screen)")
                let screenshot = app.screenshot()
                func record(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
                    if self.expected(issue) { return true }
                    // The audit misreads glass; the pixels decide (AuditRules), as in SweepTests.
                    if issue.auditType == .contrast, let element = issue.element,
                       let ratio = self.app.contrastOnScreen(of: element, in: screenshot), ratio >= 4.5 { return true }
                    let what = issue.element.map { "\($0.elementType) \"\($0.label)\" [\($0.identifier)] at \($0.frame.integral)" } ?? "no element"
                    let bar = self.app.descendants(matching: .any)["player.bar"]
                    let barText = bar.exists ? " (player at \(bar.frame.integral))" : ""
                    issues.append("\(theme) \(screen): \(issue.auditType) \(issue.compactDescription). \(what)\(barText)")
                    return true         // keep going; the list is reported below
                }
                // Contrast in its own pass: on a real iPhone the full audit lost the element on contrast flags,
                // as ShirdiVani saw on iPad (Dec 6).
                try app.performAccessibilityAudit(for: XCUIAccessibilityAuditType.all.subtracting(.contrast), record)
                try app.performAccessibilityAudit(for: .contrast, record)
            }
            let themed = ["-selectedTheme", theme]
            launch(themed)
            XCTAssertTrue(app.buttons["home.findByListening"].waitForExistence(timeout: 20))
            try audit("Home")
            app.terminate()
            launch(themed + ["-ABOpen", "bani:2"])
            XCTAssertTrue(app.descendants(matching: .any)["gurbani.line"].firstMatch.waitForExistence(timeout: 20))
            try audit("Japji Sahib")
            app.terminate()
            launch(themed + ["-ABOpen", "settings"])
            sleep(2)
            try audit("Settings")
            app.terminate()
            launch(themed + ["-ABListen"])
            sleep(3)
            try audit("Find by listening")
            app.terminate()
        }

        let report = XCTAttachment(string: issues.isEmpty ? "No issues." : issues.joined(separator: "\n"))
        report.name = "Accessibility issues"
        report.lifetime = .keepAlways
        add(report)
        XCTAssertTrue(issues.isEmpty, "\(issues.count) accessibility issues:\n" + issues.joined(separator: "\n"))
    }

    /// Issues that are expected, each for a reason (Dec 5, #714, narrowed after its review):
    /// - Previews of a line, on Home ("home.preview") and in lists ("line.preview"), are cut short on purpose;
    ///   tapping opens the line.
    /// - The theme samples (ੴ) and the small and large letters at the ends of the text size slider (ੳ) are
    ///   pictures of a setting, drawn at a fixed size.
    /// - The theme names in Settings grow with the text size (checked by eye at the largest size on Dec 5, one
    ///   column there); the audit marks them anyway, likely because of the fixed-size sample above each.
    /// - The Gurbani lines' text grows with the iPhone's text size through the app's own scale (ContentView's
    ///   dynamicTypeScale), which the audit can't see; checked by eye at the largest size on Dec 5.
    /// - The player stops growing at the first accessibility size on purpose, so the page keeps room to read.
    /// - The system's screen title, kept in place but not drawn, under the app's own (AuditRules.isSystemTitle).
    /// - The player's "Continue from" line (player.continue), three lines at most on purpose: it points to the
    ///   place to continue, which the page shows in full, and the player stays short at the largest text sizes.
    ///   At AX-XL a long line ends in "..." (Ang 618, Dec 6); on Nikhil's iPhone 15 Pro it was flagged though whole.
    /// - Contrast on page content passing under the top bar, the search field or the player, or off the
    ///   screen, which the audit measures against the bar or iOS's scroll-edge fade. Text in the clear
    ///   reading area, and anything drawn on a bar, is always checked.
    private func expected(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard let element = issue.element else { return false }
        switch issue.auditType {
        case .textClipped:
            return ["home.preview", "line.preview"].contains(element.identifier) || app.isSystemTitle(element)
                || element.identifier == "player.continue"
        case .dynamicType:
            return ["ੴ", "ੳ", "Sattva", "Parchment", "Dusk", "Lotus"].contains(element.label)
                || app.isInside(element, identifier: "gurbani.line") || app.isInside(element, identifier: "player.bar")
                || app.isSystemTitle(element)
        case .contrast:
            return app.isUnderABar(element)
        default:
            return false
        }
    }
}
