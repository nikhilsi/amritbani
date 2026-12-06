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

    private let screens: [(name: String, arguments: [String])] = [
        ("Home", []),
        ("Japji Sahib", ["-ABOpen", "bani:2"]),
        ("Ang 618", ["-ABOpen", "page:G:618"]),
        ("Options", ["-ABOpen", "bani:2", "-ABOptions"]),
        ("Learn", ["-ABOpen", "bani:2", "-ABLearn"]),
        ("Add a family voice", ["-ABOpen", "bani:2", "-ABAddVoice"]),
        ("Find by listening", ["-ABListen"]),
        ("Settings", ["-ABOpen", "settings"]),
        ("Downloads", ["-ABOpen", "downloads"]),
        ("Family voices", ["-ABOpen", "family-voices"]),
        ("Help", ["-ABOpen", "help"]),
        ("About", ["-ABOpen", "about"]),
    ]

    private let languages = ["en", "pa", "hi"]

    private let sizes: [(name: String, category: String)] = [
        ("default", "UICTContentSizeCategoryL"),
        ("XXXL", "UICTContentSizeCategoryXXXL"),
        ("AX-XL", "UICTContentSizeCategoryAccessibilityXL"),
    ]

    func testSweep() throws {
        var issues: [String] = []
        var byEye: [String] = []
        for language in languages {
            for size in sizes {
                for screen in screens {
                    app = XCUIApplication()
                    app.launchArguments = ["-hasSeenOnboarding", "YES", "-UIPreferredContentSizeCategoryName", size.category]
                    if language != "en" {
                        app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", "\(language)_IN"]
                    }
                    app.launchArguments += screen.arguments
                    app.launch()
                    sleep(screen.name == "Learn" ? 8 : 4)
                    let label = "\(language) \(size.name) \(screen.name)"
                    let shot = XCTAttachment(screenshot: app.screenshot())
                    shot.name = label
                    shot.lifetime = .keepAlways
                    add(shot)
                    try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion]) { issue in
                        if let element = issue.element, issue.auditType == .textClipped,
                           element.identifier == "home.preview" { return true }   // cut short on purpose
                        let what = issue.element.map { "\($0.elementType) \"\($0.label)\" [\($0.identifier)] at \($0.frame.integral)" } ?? "no element"
                        let line = "\(label): \(issue.auditType) \(issue.compactDescription). \(what)"
                        // Flags a person has looked at (SweepReviewed.swift) are listed again; new ones fail.
                        let device = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
                        let key = "\(device) \(label): \(issue.element?.label ?? "no element")"
                        // The Options panel cuts its rows off at its lower edge until they're scrolled up; the
                        // audit flags them without naming one, and which ones changes from run to run (Dec 5).
                        let panelEdge = issue.element == nil && screen.name == "Options"
                        // The system's title, kept but not drawn (AuditRules.isSystemTitle), is skipped outright.
                        if issue.auditType == .textClipped, let element = issue.element, self.app.isSystemTitle(element) { return true }
                        if issue.auditType == .textClipped && (reviewedClipping.contains(key) || panelEdge) {
                            byEye.append(line)
                        } else {
                            issues.append(line)
                        }
                        return true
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

    func testThemes() throws {
        var issues: [String] = []
        var overruled: [String] = []
        for theme in ["sattva", "parchment", "dusk", "lotus"] {
            for screen in screens {
                app = XCUIApplication()
                app.launchArguments = ["-hasSeenOnboarding", "YES", "-selectedTheme", theme,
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
