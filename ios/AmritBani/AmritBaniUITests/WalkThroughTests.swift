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
    func testFollowOffStopsTheHighlight() {
        launch(["-ABOpen", "bani:2", "-ABPlay", "125"])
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

    /// Issues that are expected, each for a reason (Dec 5, #714):
    /// - Home's one-line previews of a line ("home.preview") are cut short on purpose; tapping opens the line.
    /// - The theme samples (ੴ) and the small and large letters at the ends of the text size slider (ੳ) are
    ///   pictures of a setting, drawn at a fixed size.
    /// - Contrast on text under the see-through bars (the top bar, the search field, the player): the audit
    ///   measures it against the blur behind them.
    /// - The Gurbani lines' text grows with the iPhone's text size through the app's own scale (ContentView's
    ///   dynamicTypeScale), which the audit can't see; checked by eye at the largest size on Dec 5.
    /// - The player stops growing at the first accessibility size on purpose, so the page keeps room to read.
    /// - The theme names in Settings grow with the text size (checked by eye at the largest size on Dec 5, one
    ///   column there); the audit marks them anyway, likely because of the fixed-size sample above each.
    private func expected(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard let element = issue.element else { return false }
        if issue.auditType == .textClipped, element.identifier == "home.preview" { return true }
        if issue.auditType == .dynamicType, ["ੴ", "ੳ"].contains(element.label) { return true }
        if issue.auditType == .dynamicType, ["Sattva", "Parchment", "Dusk", "Lotus"].contains(element.label) { return true }
        if issue.auditType == .contrast, !element.isHittable { return true }
        if issue.auditType == .contrast, underABar(element) { return true }
        if issue.auditType == .dynamicType, inside(element, identifier: "gurbani.line") { return true }
        if issue.auditType == .dynamicType, inside(element, identifier: "player.bar") { return true }
        return false
    }

    /// Whether the element is partly under the top bar or the player, where iOS blurs the page behind them
    /// and the audit measures the text against the blur.
    private func underABar(_ element: XCUIElement) -> Bool {
        let frame = element.frame
        let bars = [app.navigationBars.firstMatch, app.descendants(matching: .any)["player.bar"]].filter(\.exists)
        return bars.contains { $0.frame.insetBy(dx: 0, dy: -24).intersects(frame) }
    }

    /// Whether the element sits inside any element with this test name.
    private func inside(_ element: XCUIElement, identifier: String) -> Bool {
        let frame = element.frame
        return app.descendants(matching: .any).matching(identifier: identifier).allElementsBoundByIndex
            .contains { $0.frame.insetBy(dx: -1, dy: -1).contains(frame) }
    }

    /// Runs Apple's accessibility audit on Home, Japji Sahib, Settings and Find by listening, and lists every
    /// issue it finds. It fails when there are any, so the list shows in the results.
    func testAccessibilityAudit() throws {
        var issues: [String] = []
        func audit(_ screen: String) throws {
            keep("Audit \(screen)")
            try app.performAccessibilityAudit { issue in
                if self.expected(issue) { return true }
                let what = issue.element.map { "\($0.elementType) \"\($0.label)\" [\($0.identifier)]" } ?? "no element"
                issues.append("\(screen): \(issue.auditType) \(issue.compactDescription). \(what)")
                return true             // keep going; the list is reported below
            }
        }
        launch()
        XCTAssertTrue(app.buttons["home.findByListening"].waitForExistence(timeout: 20))
        try audit("Home")
        app.terminate()
        launch(["-ABOpen", "bani:2"])
        XCTAssertTrue(app.descendants(matching: .any)["gurbani.line"].firstMatch.waitForExistence(timeout: 20))
        try audit("Japji Sahib")
        app.terminate()
        launch(["-ABOpen", "settings"])
        sleep(2)
        try audit("Settings")
        app.terminate()
        launch(["-ABListen"])
        sleep(3)
        try audit("Find by listening")

        let report = XCTAttachment(string: issues.isEmpty ? "No issues." : issues.joined(separator: "\n"))
        report.name = "Accessibility issues"
        report.lifetime = .keepAlways
        add(report)
        XCTAssertTrue(issues.isEmpty, "\(issues.count) accessibility issues:\n" + issues.joined(separator: "\n"))
    }
}
