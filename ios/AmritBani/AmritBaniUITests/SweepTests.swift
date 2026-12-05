import XCTest

/// Sweeps (#714, step 5 of docs/testing/test-plan.md): the main screens in English, Punjabi and Hindi, at the
/// default text size, the largest standard size and a large accessibility size. Each screen keeps a screenshot
/// and runs Apple's audit for cut-off text, missing labels and small tap areas (contrast is covered in every
/// theme by WalkThroughTests). Run it on an iPhone and an iPad. Debug build only: it uses the launch arguments.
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
                        issues.append("\(label): \(issue.auditType) \(issue.compactDescription). \(what)")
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
        XCTAssertTrue(issues.isEmpty, "\(issues.count) sweep issues:\n" + issues.joined(separator: "\n"))
    }
}
