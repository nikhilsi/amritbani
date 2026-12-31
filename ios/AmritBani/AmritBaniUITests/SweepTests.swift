import XCTest

/// Sweeps (#714, step 5 of docs/testing/test-plan.md). Debug build only: it uses the launch arguments.
/// Run it on an iPhone and an iPad.
/// - testSweep: the main screens in English, Punjabi and Hindi, at the default text size, the largest standard
///   size and a large accessibility size, with a screenshot of each and Apple's audit for cut-off text, missing
///   labels and small tap areas.
/// - testThemes: the same screens in all four themes, with the audit for contrast.
final class SweepTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
    }

    override func tearDown() {
        app?.terminate()
    }

    private let allScreens: [(name: String, arguments: [String])] = [
        ("Onboarding", ["-hasSeenOnboarding", "NO"]),
        ("Home", []),
        ("Japji Sahib", ["-ABOpen", "bani:2"]),
        ("Ang 618", ["-ABOpen", "page:G:618"]),
        ("A long-named bani", ["-ABOpen", "bani:101"]),     // Ramkali ki Var (Rai Balvand and Satta): the title wraps
        ("Options", ["-ABOpen", "bani:2", "-ABOptions"]),
        ("Learn", ["-ABOpen", "bani:2", "-ABLearn"]),
        ("Add a family voice", ["-ABOpen", "bani:2", "-ABAddVoice"]),
        ("Find by listening", ["-ABListen"]),
        ("Settings", ["-ABOpen", "settings"]),
        ("Downloads", ["-ABOpen", "downloads"]),
        ("My recordings, empty", ["-ABClearRecordings", "-ABOpen", "recordings"]),
        ("My recordings", ["-ABSampleRecordings", "-ABOpen", "recordings"]),
        ("A recording", ["-ABSampleRecordings", "-ABOpen", "my-recording"]),
        ("An ang with a recording", ["-ABSampleRecordings", "-ABOpen", "page:G:819"]),
        ("Record this shabad", ["-ABOpen", "line:34821", "-ABRecord"]),
        ("Favorites", ["-ABFavorites", "3241,3240", "-ABOpen", "favorites"]),
        ("Hukamnama", ["-ABOpen", "hukamnama"]),
        ("Help", ["-ABOpen", "help"]),
        ("About", ["-ABOpen", "about"]),
    ]

    /// All of them, or those named in SWEEP_SCREENS ("Home,My recordings"), after a change to a few.
    private var screens: [(name: String, arguments: [String])] {
        guard let wanted = ProcessInfo.processInfo.environment["SWEEP_SCREENS"]?.split(separator: ",").map(String.init) else { return allScreens }
        return allScreens.filter { wanted.contains($0.name) }
    }

    /// All three, or those named in SWEEP_LANGUAGES ("pa,hi"), so one Simulator can take each: run xcodebuild with
    /// TEST_RUNNER_SWEEP_LANGUAGES set.
    private let languages = (ProcessInfo.processInfo.environment["SWEEP_LANGUAGES"] ?? "en,pa,hi").split(separator: ",").map(String.init)

    private let sizes: [(name: String, category: String)] = [
        ("default", "UICTContentSizeCategoryL"),
        ("XXXL", "UICTContentSizeCategoryXXXL"),
        ("AX-XL", "UICTContentSizeCategoryAccessibilityXL"),
    ]

    /// Every screen but onboarding starts past onboarding, and every launch shows the same Hukamnama
    /// (Dec 6's), so the screen and its flags don't change with the day (review, Dec 6).
    private func onboarded(_ screen: (name: String, arguments: [String])) -> [String] {
        (screen.arguments.contains("-hasSeenOnboarding") ? [] : ["-hasSeenOnboarding", "YES"])
            + ["-ABHukamnama", "2026-12-06:30905-30925"]
    }

    func testSweep() throws {
        var issues: [String] = []
        var byEye: [String] = []
        for language in languages {
            for size in sizes {
                for screen in screens {
                    app = XCUIApplication()
                    app.launchArguments = onboarded(screen) + ["-UIPreferredContentSizeCategoryName", size.category]
                    if language != "en" {
                        app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", "\(language)_IN"]
                    }
                    app.launchArguments += screen.arguments
                    app.launch()
                    sleep(screen.name == "Learn" ? 8 : 4)
                    // At the largest size, the lower half too: a second look after one swipe up (Dec 5: the
                    // first screenful hid the rows lower down, where layouts break first).
                    let views = size.name == "AX-XL" ? ["", " (scrolled)"] : [""]
                    for view in views {
                        if !view.isEmpty {
                            app.swipeUp()
                            // On the Options panel the first swipe only makes the panel taller (review, Dec 6).
                            if screen.name == "Options" { sleep(2); app.swipeUp() }
                            sleep(3)                                    // until the page stops moving
                        }
                        let label = "\(language) \(size.name) \(screen.name)\(view)"
                        let shot = XCTAttachment(screenshot: app.screenshot())
                        shot.name = label
                        shot.lifetime = .keepAlways
                        add(shot)
                        try audit(label: label, screen: screen.name, issues: &issues, byEye: &byEye)
                    }
                    app.terminate()
                }
            }
        }
        let report = XCTAttachment(string: issues.isEmpty ? "No issues." : issues.joined(separator: "\n"))
        report.name = "Sweep issues"
        report.lifetime = .keepAlways
        add(report)
        let look = XCTAttachment(string: byEye.isEmpty ? "Nothing." : byEye.joined(separator: "\n"))
        look.name = "Sweep, looked at before"
        look.lifetime = .keepAlways
        add(look)
        XCTAssertTrue(issues.isEmpty, "\(issues.count) sweep issues:\n" + issues.joined(separator: "\n"))
    }

    /// The audit for cut-off text, labels and tap areas on what's on screen now. Flags a person has looked at
    /// (SweepReviewed.swift) are listed again; new ones fail.
    private func audit(label: String, screen: String, issues: inout [String], byEye: inout [String]) throws {
        var found: [String] = [], seen: [String] = []
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion]) { issue in
            // Cut short on purpose: Home's and the lists' previews always; the player's "Continue from" line only
            // at the accessibility sizes, where three lines can't hold a long one (review of 80384e9).
            if let element = issue.element, issue.auditType == .textClipped,
               ["home.preview", "line.preview"].contains(element.identifier)
                || (element.identifier == "player.continue" && label.contains("AX-")) { return true }
            let what = issue.element.map { "\($0.elementType) \"\($0.label)\" [\($0.identifier)] at \($0.frame.integral)" } ?? "no element"
            let line = "\(label): \(issue.auditType) \(issue.compactDescription). \(what)"
            // Flags a person has looked at (SweepReviewed.swift) are listed again; new ones fail.
            let device = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
            let key = "\(device) \(label): \(issue.element?.label ?? "no element")"
            // The Options panel cuts its rows off at its lower edge until they're scrolled up, and a
            // reader scrolled by the sweep cuts lines at the screen's edge and under the player; the audit
            // flags them without naming one, and which ones changes from run to run (Dec 5 and 6).
            let panelEdge = issue.element == nil
                && (screen == "Options" || (label.hasSuffix("(scrolled)") && ["Japji Sahib", "Ang 618"].contains(screen)))
            // The system's title, kept but not drawn (AuditRules.isSystemTitle), is skipped outright.
            if issue.auditType == .textClipped, let element = issue.element, self.app.isSystemTitle(element) { return true }
            // The flagged element's own picture, taken now: a crop of the screenshot taken before the
            // audit can show the wrong spot, since the audit may move the page (Dec 6).
            if issue.auditType == .textClipped, let element = issue.element, element.exists {
                let picture = XCTAttachment(screenshot: element.screenshot())
                picture.name = "Flagged: \(label): \(element.label)"
                picture.lifetime = .keepAlways
                self.add(picture)
            }
            if issue.auditType == .textClipped && (reviewedClipping.contains(key) || panelEdge) {
                seen.append(line)
            } else {
                found.append(line)
            }
            return true
        }
        issues += found
        byEye += seen
    }

    func testThemes() throws {
        var issues: [String] = []
        var overruled: [String] = []
        for theme in ["sattva", "parchment", "dusk", "lotus"] {
            for screen in screens {
                app = XCUIApplication()
                app.launchArguments = onboarded(screen) + ["-selectedTheme", theme,
                                       "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL",
                                       "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + screen.arguments
                app.launch()
                sleep(screen.name == "Learn" ? 8 : 4)
                let label = "\(theme) \(screen.name)"
                let screenshot = app.screenshot()
                let shot = XCTAttachment(screenshot: screenshot)
                shot.name = label
                shot.lifetime = .keepAlways
                add(shot)
                try app.performAccessibilityAudit(for: .contrast) { issue in
                    // Page content passing under a bar is measured against the bar (AuditRules). A button that
                    // can't be used yet keeps the system's dimmed look on purpose; contrast rules (WCAG 1.4.3)
                    // leave out controls that are switched off.
                    if let element = issue.element, self.app.isUnderABar(element) || !element.isEnabled { return true }
                    // The audit misreads glass; the pixels decide (AuditRules), and what they overrule is listed.
                    if let element = issue.element, let ratio = self.app.contrastOnScreen(of: element, in: screenshot), ratio >= 4.5 {
                        overruled.append("\(label): \"\(element.label)\" measures \(String(format: "%.1f", ratio)):1 on screen")
                        return true
                    }
                    let what = issue.element.map { "\($0.elementType) \"\($0.label)\" [\($0.identifier)] at \($0.frame.integral)" } ?? "no element"
                    issues.append("\(label): \(issue.compactDescription). \(what)")
                    return true
                }
                app.terminate()
            }
        }
        let report = XCTAttachment(string: issues.isEmpty ? "No issues." : issues.joined(separator: "\n"))
        report.name = "Theme issues"
        report.lifetime = .keepAlways
        add(report)
        let pixels = XCTAttachment(string: overruled.isEmpty ? "None." : overruled.joined(separator: "\n"))
        pixels.name = "Contrast the screenshot overruled"
        pixels.lifetime = .keepAlways
        add(pixels)
        XCTAssertTrue(issues.isEmpty, "\(issues.count) theme issues:\n" + issues.joined(separator: "\n"))
    }
}
