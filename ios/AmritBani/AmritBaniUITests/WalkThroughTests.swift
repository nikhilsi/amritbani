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

    // MARK: 1c. The 1.1 fixes (found reading the code for Android, Dec 28)

    /// On the Simulator, the first part of Sri Guru Granth Sahib Ji (Angs 1 to 25) from the repo's own copy.
    private func localBook() throws -> [String] {
        #if targetEnvironment(simulator)
        let part = repoRoot.appendingPathComponent("data/raw/audio/books-m4a-128k/sggs-dgs/AGGS-01 Recital Sri Aad Guru Granth Sahib Paath.m4a")
        guard FileManager.default.fileExists(atPath: part.path) else { return [] }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amritbani-book", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        let books = folder.appendingPathComponent("books/sggs-dgs-128k", isDirectory: true)
        try FileManager.default.createDirectory(at: books, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: books.appendingPathComponent("50001.m4a"), withDestinationURL: part)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return ["-ABBaseURL", folder.absoluteString]
        #else
        return []
        #endif
    }

    /// Paused on Ang 1, then turned to Ang 3: Play starts from Ang 3, as Help says. It used to go back to Ang 1.
    func testPlayStartsFromTheAngOnScreen() throws {
        launch(["-followAlong", "YES", "-ABOpen", "page:G:1", "-ABPlay", "20"] + (try localBook()))
        let play = app.buttons["player.play"]
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 30), "a line is lit on Ang 1")
        play.tap()
        XCTAssertEqual(play.label, "Play", "paused")
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["Ang 2"].firstMatch.waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["Ang 3"].firstMatch.waitForExistence(timeout: 5))
        play.tap()
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 30), "a line on the ang on screen is lit")
        sleep(2)
        XCTAssertTrue(app.staticTexts["Ang 3"].firstMatch.exists, "still on Ang 3")
        XCTAssertFalse(app.staticTexts["Ang 1"].firstMatch.exists, "it didn't go back to Ang 1")
        keep("Ang 3 playing")

        // Paused and played on the same page, it carries on from where it stopped.
        play.tap()
        let slider = app.sliders["Position"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5), "paused on the page it's playing, the position shows")
    }

    /// Continue from a line far down an ang: the page goes to it at once, not when the next line starts (found in the
    /// Android app, Dec 30).
    func testPlayGoesToTheSavedLineAtOnce() throws {
        let book = try localBook()
        launch(["-followAlong", "YES", "-ABOpen", "page:G:1", "-ABPlay", "66"] + book)
        let play = app.buttons["player.play"]
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 30), "a line far down Ang 1 is lit")
        play.tap()
        XCTAssertEqual(play.label, "Play", "paused")
        sleep(1)
        app.terminate()
        launch(["-followAlong", "YES", "-ABOpen", "page:G:1"] + book)
        XCTAssertTrue(app.descendants(matching: .any)["player.continue"].waitForExistence(timeout: 20), "Play offers the saved line")
        XCTAssertEqual(litLines.count, 0, "the ang opens at its top")
        play.tap()
        let slider = app.sliders["Position"]
        XCTAssertTrue(slider.waitForExistence(timeout: 15), "it plays")
        play.tap()
        XCTAssertGreaterThan(seconds(slider.value as? String), 55, "from the saved line")
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 3), "the saved line is on screen")
        let line = litLines.firstMatch.frame
        XCTAssertTrue(line.minY > 0 && line.maxY < play.frame.minY, "and above the player: \(line)")
        keep("At the saved line")
    }

    /// With Follow off, the recitation moves on to another ang while the page stays. Pause, then Play, carries on
    /// where it stopped: the page being read elsewhere isn't a new starting point (review of the 1.1 fixes, 1).
    func testPauseWithFollowOffKeepsThePlace() throws {
        // From a tapped line, then the slider: Play from the page's top has its own rule (earliestPage).
        launch(["-followAlong", "NO", "-ABOpen", "page:G:1"] + (try localBook()))
        let play = app.buttons["player.play"], slider = app.sliders["Position"]
        let line = app.descendants(matching: .any).matching(identifier: "gurbani.line").element(boundBy: 1)
        XCTAssertTrue(line.waitForExistence(timeout: 20))
        line.tap()
        XCTAssertTrue(slider.waitForExistence(timeout: 15), "playing from the line")
        slider.adjust(toNormalizedSliderPosition: 0.1)       // about 6 minutes in; Ang 3 starts at 3:50
        sleep(2)
        play.tap()
        XCTAssertEqual(play.label, "Play", "paused")
        XCTAssertTrue(app.staticTexts["Ang 1"].firstMatch.exists, "the page stayed on Ang 1")
        XCTAssertTrue(slider.waitForExistence(timeout: 3), "the position still shows")
        let before = seconds(slider.value as? String)
        XCTAssertGreaterThan(before, 235, "it was past Ang 1")
        play.tap()
        sleep(2)
        XCTAssertGreaterThanOrEqual(seconds(slider.value as? String), before, "it carries on from there")
        XCTAssertLessThan(seconds(slider.value as? String), before + 30)
        keep("Follow off, carried on")
    }

    /// Paused on Ang 1, then a line on Ang 3 opened from Favorites and played there, paused, and back: Ang 1's Play
    /// starts from Ang 1, not from Ang 3 under it (second review, finding 1).
    func testBackOnAPagePlayStartsFromIt() throws {
        try simulatorOnly()
        launch(["-followAlong", "NO", "-ABFavorites", "100", "-ABOpen", "page:G:1"] + (try localBook()))
        let play = app.buttons["player.play"], slider = app.sliders["Position"]
        let line = app.descendants(matching: .any).matching(identifier: "gurbani.line").element(boundBy: 1)
        XCTAssertTrue(line.waitForExistence(timeout: 20))
        line.tap()
        XCTAssertTrue(slider.waitForExistence(timeout: 15), "playing on Ang 1")
        play.tap()
        app.navigationBars.buttons["Favorites"].tap()
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH '. Ang 3'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(app.staticTexts["Ang 3"].firstMatch.waitForExistence(timeout: 10))
        play.tap()
        XCTAssertTrue(slider.waitForExistence(timeout: 15))
        sleep(2)
        XCTAssertGreaterThan(seconds(slider.value as? String), 220, "playing from Ang 3")
        play.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars.staticTexts["Favorites"].waitForExistence(timeout: 10) || app.staticTexts["Favorites"].waitForExistence(timeout: 2))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["Ang 1"].firstMatch.waitForExistence(timeout: 10))
        play.tap()
        XCTAssertTrue(slider.waitForExistence(timeout: 15))
        sleep(2)
        XCTAssertLessThan(seconds(slider.value as? String), 100, "playing from Ang 1")
        keep("Back on Ang 1")
    }

    /// "4:12" in seconds.
    private func seconds(_ clock: String?) -> Int {
        (clock ?? "").split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 }
    }

    /// Tests that set favorites or remove downloads run on the Simulator only: on the phone they'd replace the
    /// listener's own.
    private func simulatorOnly() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("It would change the favorites or downloads on the phone.")
        #endif
    }

    /// A line opened from Favorites is marked and Follow holds still. Playing ends that: only the line being
    /// recited is marked, and it's in view. The mark used to stay, and the page stopped following.
    func testPlayingEndsTheHoldOnAnOpenedLine() throws {
        try simulatorOnly()
        launch(["-followAlong", "YES", "-ABFavorites", "20", "-ABOpen", "page:G:1", "-ABPlay", "20"] + (try localBook()))
        let play = app.buttons["player.play"]
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 30), "a line is lit on Ang 1")
        play.tap()
        app.navigationBars.buttons["Favorites"].tap()
        // Its label ends with its place; the Back button is just "Ang 1".
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH '. Ang 1'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the favorite is listed")
        row.tap()
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 5), "the opened line is marked")
        keep("Opened at the line")
        play.tap()
        let one = expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: litLines)
        XCTAssertEqual(XCTWaiter().wait(for: [one], timeout: 15), .completed, "only the recited line is marked, not the opened one too")
        // The next line brings itself into view.
        let first = litLines.firstMatch.label
        let moved = expectation(for: NSPredicate(block: { [litLines] _, _ in litLines.count == 1 && litLines.firstMatch.label != first && litLines.firstMatch.isHittable }), evaluatedWith: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [moved], timeout: 45), .completed, "the page follows the recitation")
        keep("Following again")
    }

    /// Back on a page opened at a line, after reading on and opening another screen, the page stays where it was
    /// left. It used to jump to the line again.
    func testComingBackDoesNotJumpToTheOpenedLine() {
        launch(["-ABOpen", "line:23"])
        let lines = app.descendants(matching: .any).matching(identifier: "gurbani.line")
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 20), "the opened line is marked")
        XCTAssertTrue(litLines.firstMatch.isHittable)
        for _ in 0..<4 { app.swipeDown() }
        XCTAssertTrue(lines.firstMatch.isHittable, "scrolled back to the top")
        let top = app.staticTexts["Sri Guru Granth Sahib Ji"].firstMatch
        XCTAssertTrue(top.isHittable)
        app.navigationBars.buttons["Favorites"].tap()
        XCTAssertTrue(app.navigationBars.staticTexts["Favorites"].waitForExistence(timeout: 10) || app.staticTexts["Favorites"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(top.waitForExistence(timeout: 10))
        sleep(1)
        XCTAssertTrue(top.isHittable, "still at the top, where the reader left it")
        keep("Back at the top")
    }

    /// A line of the Hukamnama can be kept and shared, as Help says of any line. And Home's row shows Roman
    /// letters only in English.
    func testHukamnamaLines() throws {
        try simulatorOnly()
        let pinned = ["-ABHukamnama", "2026-12-06:30905-30925"]
        launch(pinned + ["-ABFavorites", "", "-ABOpen", "hukamnama"])
        let line = app.descendants(matching: .any).matching(identifier: "gurbani.line").element(boundBy: 1)
        XCTAssertTrue(line.waitForExistence(timeout: 20))
        line.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Add to Favorites"].waitForExistence(timeout: 5), "touch and hold offers Favorites")
        XCTAssertTrue(app.buttons["Share"].exists, "and Share")
        keep("Hukamnama line menu")
        app.terminate()
        launch(pinned, language: "pa")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'ਹੁਕਮਨਾਮਾ'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        XCTAssertNil(row.label.rangeOfCharacter(from: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz")),
                     "in Punjabi the row has no Roman letters: \(row.label)")
        keep("Punjabi Home")
    }

    /// The Downloads line moves while files are still arriving and never goes back, and Stop ends it. Needs the
    /// internet: the Dasam Granth (3.2 GB), stopped after about 10 seconds, and what landed removed, however the
    /// test ends.
    func testTheDownloadLineMoves() throws {
        try simulatorOnly()
        let answered = expectation(description: "the server answers")
        URLSession.shared.dataTask(with: URL(string: "https://audio.amritbani.app/models/kirtan-v2/manifest.json")!) { data, _, _ in
            if data != nil { answered.fulfill() }
        }.resume()
        try XCTSkipIf(XCTWaiter().wait(for: [answered], timeout: 15) != .completed, "No internet")
        func removeAll() {
            launch(["-ABOpen", "downloads", "-ABRemove", "dasam-dgs"])      // stops one left running, too
            _ = app.staticTexts["Downloads"].waitForExistence(timeout: 15)
            sleep(1)
            app.terminate()
        }
        removeAll()
        addTeardownBlock { removeAll() }
        launch(["-ABOpen", "downloads", "-ABDownload", "dasam-dgs"])
        let line = app.descendants(matching: .any)["downloads.progress.dasam-dgs"]
        for _ in 0..<3 where !line.exists { app.swipeUp() }
        XCTAssertTrue(line.waitForExistence(timeout: 10), "the row says it's downloading")
        var seen: [Double] = []
        for _ in 0..<5 {
            seen.append(megabytes(line.label))
            sleep(2)
        }
        keep("Downloading")
        XCTAssertGreaterThan(seen.last ?? 0, seen.first ?? 0, "the line moves: \(seen)")
        XCTAssertEqual(seen, seen.sorted(), "and never goes back: \(seen)")
        app.buttons["Stop"].firstMatch.tap()
        XCTAssertTrue(waitUntilGone(app.descendants(matching: .any).matching(identifier: "downloads.progress.dasam-dgs"), timeout: 5), "Stop ends it")
        sleep(3)
        XCTAssertFalse(line.exists, "and it stays stopped")
        keep("Stopped")
    }

    /// A bani in a list: not the "Continue: Anand Sahib" button a saved place puts above it.
    private func baniRow(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT label BEGINSWITH 'Continue'", name)).firstMatch
    }

    /// The Morning set played to its end: Play starts it again from Japji Sahib, not Anand Sahib over (Nikhil, Dec
    /// 28). A line tapped after the end still plays there.
    func testPlayAfterASetEndsStartsItOver() throws {
        launch(["-followAlong", "YES", "-ABOpen", "set:morning", "-ABPlay", "99999"] + (try localAudio()))
        func openLast() {
            let last = baniRow("Anand Sahib")
            XCTAssertTrue(last.waitForExistence(timeout: 20))
            last.tap()
        }
        let play = app.buttons["player.play"], slider = app.sliders["Position"]
        // It plays from its last second, so the set ends at once.
        func waitForTheEnd() {
            XCTAssertTrue(slider.waitForExistence(timeout: 20), "Anand Sahib is loaded")
            let ended = expectation(for: NSPredicate(block: { _, _ in play.label == "Play" && (slider.value as? String) == "0:00" }), evaluatedWith: nil)
            XCTAssertEqual(XCTWaiter().wait(for: [ended], timeout: 20), .completed, "the set has ended")
        }
        openLast()
        waitForTheEnd()
        keep("The set has ended")
        play.tap()
        XCTAssertTrue(app.staticTexts["Japji Sahib"].firstMatch.waitForExistence(timeout: 10), "Play goes back to the first bani")
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 20), "and recites it")
        XCTAssertEqual(play.label, "Pause")
        keep("From the beginning")
        app.terminate()

        launch(["-followAlong", "YES", "-ABOpen", "set:morning", "-ABPlay", "99999"] + (try localAudio()))
        openLast()
        waitForTheEnd()
        let bar = app.descendants(matching: .any)["player.bar"].frame
        let inView = app.descendants(matching: .any).matching(identifier: "gurbani.line").allElementsBoundByIndex
            .first { $0.isHittable && $0.frame.minY > 150 && $0.frame.maxY < bar.minY }
        XCTAssertNotNil(inView, "a line is in view")
        inView?.tap()
        sleep(2)
        XCTAssertEqual(play.label, "Pause", "a line tapped after the end plays")
        XCTAssertFalse(app.navigationBars.staticTexts["Japji Sahib"].exists, "in Anand Sahib, where it was tapped")
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 10))
    }

    /// Anand Sahib chosen after the Morning set has ended, from the set's list and then on its own from All banis:
    /// Play recites Anand Sahib, not the set from its start (review of the change, finding 1).
    func testABaniChosenAfterItsSetEndedPlaysItself() throws {
        for fromTheList in [true, false] {
            launch(["-followAlong", "YES", "-ABOpen", "set:morning", "-ABPlay", "99999"] + (try localAudio()))
            let play = app.buttons["player.play"], slider = app.sliders["Position"]
            func openAnand() {
                let anand = baniRow("Anand Sahib")
                XCTAssertTrue(anand.waitForExistence(timeout: 20))
                anand.tap()
            }
            openAnand()
            XCTAssertTrue(slider.waitForExistence(timeout: 20))
            let ended = expectation(for: NSPredicate(block: { _, _ in play.label == "Play" && (slider.value as? String) == "0:00" }), evaluatedWith: nil)
            XCTAssertEqual(XCTWaiter().wait(for: [ended], timeout: 20), .completed, "the set has ended")
            if fromTheList {
                app.navigationBars.buttons.element(boundBy: 0).tap()
            } else {
                app.navigationBars.buttons["Home"].tap()
                XCTAssertTrue(app.buttons["home.allBanis"].waitForExistence(timeout: 10))
                app.swipeUp()                   // with Continue or My recordings on Home, the row is under the search bar
                app.buttons["home.allBanis"].tap()
            }
            openAnand()
            XCTAssertTrue(play.waitForExistence(timeout: 10))
            XCTAssertEqual(play.label, "Play")
            play.tap()
            sleep(3)
            XCTAssertEqual(play.label, "Pause", "it plays")
            XCTAssertTrue(app.staticTexts["Anand Sahib"].firstMatch.exists)
            XCTAssertFalse(app.staticTexts["Japji Sahib"].firstMatch.exists)
            XCTAssertTrue((app.staticTexts.matching(NSPredicate(format: "label CONTAINS '5 of 5'")).firstMatch).exists, "the fifth of the set, not the first")
            keep(fromTheList ? "From the set's list" : "On its own")
            app.terminate()
        }
    }

    /// Next pressed on headphones while Add a family voice is open in a set: the sheet stays, on the same bani. It
    /// used to move the set on, and a recording being made was lost.
    func testHeadphonesNextLeavesAFamilyRecordingAlone() throws {
        launch(["-followAlong", "YES", "-ABOpen", "set:morning", "-ABPlay", "5", "-ABAddVoice", "-ABHeadphonesNext", "18,45"] + (try localAudio()))
        XCTAssertTrue(baniRow("Japji Sahib").waitForExistence(timeout: 10))
        baniRow("Japji Sahib").tap()
        let intro = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Record someone in your family reciting Japji Sahib'")).firstMatch
        XCTAssertTrue(intro.waitForExistence(timeout: 8), "Add a family voice is open, for Japji Sahib")
        sleep(18)
        XCTAssertTrue(intro.exists, "still open for Japji Sahib after Next")
        keep("The sheet stays")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '1 of 5'")).firstMatch.waitForExistence(timeout: 5), "and the set is where it was")
        // Closed, Next works again (the second press).
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '2 of 5'")).firstMatch.waitForExistence(timeout: 30), "Next moves the set on again")
    }

    /// Anand Sahib opened from the list while the set plays Japji Sahib: opening and closing Add a family voice
    /// there leaves the screen on Anand Sahib (review of the change, finding 1).
    func testClosingAFamilyVoiceStaysOnItsBani() throws {
        launch(["-followAlong", "YES", "-ABOpen", "set:morning", "-ABAddVoice"] + (try localAudio()))
        XCTAssertTrue(baniRow("Japji Sahib").waitForExistence(timeout: 20))
        baniRow("Japji Sahib").tap()
        let close = app.buttons["Close"], play = app.buttons["player.play"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.tap()
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        play.tap()
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 20), "Japji Sahib plays")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(baniRow("Anand Sahib").waitForExistence(timeout: 10))
        baniRow("Anand Sahib").tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Record someone in your family reciting Anand Sahib'")).firstMatch.waitForExistence(timeout: 10))
        close.tap()
        sleep(2)
        XCTAssertTrue(app.staticTexts["Anand Sahib"].firstMatch.exists, "still on Anand Sahib")
        XCTAssertFalse(app.navigationBars.staticTexts["Japji Sahib"].exists)
        keep("Still on Anand Sahib")
    }

    /// During the Sehaj Paath, a line on Ang 3 tapped to look something up plays, and the Sehaj Paath's place stays
    /// on Ang 1. Both angs are in one recording, where the place used to move to the tapped line.
    func testATappedLineLeavesTheSehajPaathsPlace() throws {
        launch(["-followAlong", "NO", "-ABOpen", "raags"] + (try localBook()))
        let start = app.buttons.matching(NSPredicate(format: "label == 'Play all' OR label == 'Play from Ang 1'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()
        let confirm = app.buttons["Start from Ang 1"]
        if confirm.waitForExistence(timeout: 2) { confirm.tap() }
        let play = app.buttons["player.play"], slider = app.sliders["Position"]
        XCTAssertTrue(slider.waitForExistence(timeout: 20))
        sleep(8)            // past the first line, so its place is saved
        app.swipeLeft()
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["Ang 3"].firstMatch.waitForExistence(timeout: 5))
        app.descendants(matching: .any).matching(identifier: "gurbani.line").element(boundBy: 1).tap()
        sleep(3)
        XCTAssertGreaterThan(seconds(slider.value as? String), 220, "the tapped line plays")
        play.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Continue Sehaj Paath: Ang 1"].waitForExistence(timeout: 10), "the Sehaj Paath is still on Ang 1")
        keep("The Sehaj Paath's place")
    }

    /// Go to an ang: Open stays off for a number the book doesn't have, and opens one it has (Nikhil, Dec 28).
    func testGoToTakesOnlyRealAngs() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Typing on an iOS 27 device drops letters (FB24932647).")
        #endif
        launch(["-ABOpen", "raags"])
        let goTo = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Go to an ang'")).firstMatch
        XCTAssertTrue(goTo.waitForExistence(timeout: 20))
        goTo.tap()
        let box = app.alerts.firstMatch, field = box.textFields.firstMatch, open = box.buttons["Open"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertFalse(open.isEnabled, "nothing typed")
        field.typeText("1431")
        XCTAssertFalse(open.isEnabled, "there's no Ang 1431")
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertTrue(open.isEnabled, "Ang 143 is there")
        open.tap()
        // On an iPad Simulator the test tool puts the keyboard away as it taps, and the box moves from under the tap.
        // A person needs one tap: checked with AXe's touches on the on-screen keyboard (Dec 30). Before 1.1 the
        // first one only closed the number pad's pop-up.
        if UIDevice.current.userInterfaceIdiom == .pad, open.waitForExistence(timeout: 3) { open.tap() }
        XCTAssertTrue(app.staticTexts["Ang 143"].firstMatch.waitForExistence(timeout: 10), "it opens Ang 143")
    }

    /// The whole book played to its end: Play starts it again from Ang 1. Needs the internet.
    func testPlayAfterTheBookEndsStartsItOver() throws {
        launch(["-followAlong", "YES", "-ABOpen", "page:G:1430", "-ABPlay", "99999"])
        let play = app.buttons["player.play"], slider = app.sliders["Position"]
        XCTAssertTrue(slider.waitForExistence(timeout: 20))
        let ended = expectation(for: NSPredicate(block: { _, _ in play.label == "Play" && (slider.value as? String) == "0:00" }), evaluatedWith: nil)
        try XCTSkipIf(XCTWaiter().wait(for: [ended], timeout: 60) != .completed, "The last recording didn't stream")
        XCTAssertTrue(app.staticTexts["Ang 1430"].firstMatch.exists, "the page stays at the end")
        play.tap()
        XCTAssertTrue(app.navigationBars.staticTexts["Ang 1"].waitForExistence(timeout: 15) || app.staticTexts["Ang 1"].waitForExistence(timeout: 2), "from Ang 1")
        XCTAssertEqual(play.label, "Pause")
        keep("The book from Ang 1")
    }

    /// Recordings the server doesn't have: each is tried three times (5 and 30 seconds apart), then the row says how
    /// many didn't download. Needs the internet: a folder on the server that isn't there.
    func testTheRowSaysWhatDidNotDownload() throws {
        try simulatorOnly()
        launch(["-ABOpen", "downloads", "-ABRemove", "voice.9"])
        _ = app.staticTexts["Downloads"].waitForExistence(timeout: 15)
        sleep(1)
        app.terminate()
        launch(["-ABBaseURL", "https://audio.amritbani.app/not-here/", "-ABOpen", "downloads", "-ABDownload", "voice.9"])
        XCTAssertTrue(app.descendants(matching: .any)["downloads.progress.voice.9"].waitForExistence(timeout: 15), "it's trying")
        let missed = app.descendants(matching: .any)["downloads.missed.voice.9"]
        XCTAssertFalse(missed.exists, "not after the first try")
        XCTAssertTrue(missed.waitForExistence(timeout: 120), "it says so after the last try")
        XCTAssertEqual(missed.label, "5 recordings didn't download. Tap Download to try again.")
        keep("Didn't download")
        app.terminate()
        launch(["-ABOpen", "downloads"])
        XCTAssertTrue(missed.waitForExistence(timeout: 15), "and still says so when the app is opened again")
        app.terminate()
        launch(["-ABOpen", "downloads", "-ABRemove", "voice.9"])
        XCTAssertTrue(app.staticTexts["Downloads"].waitForExistence(timeout: 15))
        XCTAssertTrue(waitUntilGone(app.descendants(matching: .any).matching(identifier: "downloads.missed.voice.9"), timeout: 5), "until it's removed or asked for again")
    }

    /// The first figure in "Downloading: 59.2 MB of 3.2 GB", in megabytes. Nothing yet reads "Zero KB".
    private func megabytes(_ label: String) -> Double {
        let words = label.split(separator: " ").map(String.init)
        guard let i = words.firstIndex(where: { Double($0) != nil || $0 == "Zero" }), i + 1 < words.count else { return 0 }
        return (Double(words[i]) ?? 0) * (["KB": 0.001, "MB": 1, "GB": 1000][words[i + 1]] ?? 0)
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

    // MARK: Recording a shabad (#804)

    /// A stretch of one of the Mac's test kirtans (16 kHz mono WAV), as a file of its own.
    private func clip(_ name: String, from: Int, to: Int) throws -> URL {
        #if !targetEnvironment(simulator)
        throw XCTSkip("The test recording is on the Mac; this one runs on the Simulator.")
        #endif
        let whole = repoRoot.appendingPathComponent("data/raw/kirtan-youtube/\(name).wav")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: whole.path),
                          "Needs data/raw/kirtan-youtube (scripts/trials/2026-12-01-kirtan/youtube.py)")
        let bytes = try Data(contentsOf: whole, options: .mappedIfSafe)
        let sound = bytes.subdata(in: (44 + from * 32_000)..<min(bytes.count, 44 + to * 32_000))
        func number<T: FixedWidthInteger>(_ x: T) -> Data { withUnsafeBytes(of: x.littleEndian) { Data($0) } }
        var file = Data("RIFF".utf8) + number(UInt32(36 + sound.count)) + Data("WAVEfmt ".utf8) + number(UInt32(16))
        file += number(UInt16(1)) + number(UInt16(1)) + number(UInt32(16_000)) + number(UInt32(32_000)) + number(UInt16(2)) + number(UInt16(16))
        file += Data("data".utf8) + number(UInt32(sound.count)) + sound
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("clip-\(name)-\(from).wav")
        try file.write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    /// The seconds on the recording's clock.
    private func seconds(on clock: XCUIElement) -> Int {
        clock.label.split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 }
    }

    /// At a kirtan: the shabad is found, Record goes on from what was already heard, the name is there and selected, and
    /// the recording is on the shabad's screen, on its ang and in My recordings.
    func testRecordingAKirtanThatWasFound() throws {
        let kirtan = try clip("iPmq5zZn4g8", from: 0, to: 120)
        launch(["-ABClearRecordings", "-ABListenFile", kirtan.path])
        XCTAssertFalse(app.buttons["home.recordings"].exists, "Home has no My recordings row before the first one")
        app.buttons["home.findByListening"].tap()
        let download = app.buttons["Download"]
        if download.waitForExistence(timeout: 3) { download.tap() }
        let record = app.buttons["listen.record.likely"]
        XCTAssertTrue(record.waitForExistence(timeout: 180), "the likely shabad has Record")
        keep("1 Record on each result")
        record.tap()
        let clock = app.staticTexts["record.clock"]
        XCTAssertTrue(clock.waitForExistence(timeout: 5), "it's recording")
        XCTAssertGreaterThanOrEqual(seconds(on: clock), 10, "it starts with what was heard while finding the shabad")
        XCTAssertTrue(app.staticTexts["Hold your iPhone near the kirtan."].exists || app.staticTexts["Hold your iPad near the kirtan."].exists)
        keep("2 Recording")
        app.buttons["Pause"].tap()
        let paused = seconds(on: clock)
        Thread.sleep(forTimeInterval: 2)
        XCTAssertLessThanOrEqual(seconds(on: clock) - paused, 1, "nothing is recorded while it's paused")
        app.buttons["Resume"].tap()
        Thread.sleep(forTimeInterval: 8)
        app.buttons["Finish"].tap()
        let name = app.textFields["record.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "it asks for a name")
        XCTAssertTrue((name.value as? String ?? "").hasPrefix("Kirtan, "), "the name is filled in, not: \(name.value ?? "")")
        keep("3 The name, selected")
        name.typeText("Bhai Sarabjit Singh")
        XCTAssertEqual(name.value as? String, "Bhai Sarabjit Singh", "typing replaces the name that was there")
        app.buttons["record.save"].tap()
        XCTAssertTrue(app.staticTexts["Bhai Sarabjit Singh"].waitForExistence(timeout: 5), "its own screen")
        XCTAssertTrue(app.buttons["Play"].exists, "it doesn't play by itself while the kirtan is going on")
        keep("4 The recording")
        waitForTheLines()
        app.buttons["player.play"].tap()
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 30), "a line lights as it plays")
        keep("5 Playing")
        app.buttons["player.play"].tap()
        let ang = app.buttons["Open Ang 201"].firstMatch
        // At the end of the shabad, and clear of the player, which counts as no obstacle to isHittable.
        let player = app.descendants(matching: .any)["player.bar"].frame.minY
        for _ in 0..<8 where !(ang.exists && ang.frame.maxY < player) { app.swipeUp() }
        ang.tap()
        XCTAssertTrue(app.staticTexts["Ang 201"].waitForExistence(timeout: 8))
        let card = app.buttons["recording.card"]
        // The ang opens at the line, with the card just above it: a short drag, since a swipe flies past.
        let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        for _ in 0..<6 where !(card.exists && card.isHittable) {
            middle.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)))
        }
        XCTAssertTrue(card.exists, "the ang has the recording's card")
        keep("6 The card on the ang")
        app.buttons["Home"].tap()
        XCTAssertTrue(app.buttons["home.recordings"].waitForExistence(timeout: 5), "Home has My recordings now")
        keep("7 Home")
    }

    private func waitForTheLines() {
        let getting = app.staticTexts.matching(NSPredicate(format: "label == 'Getting the lines ready'"))
        XCTAssertTrue(waitUntilGone(getting, timeout: 60), "the lines are ready")
    }

    /// iOS closes the app in the middle of a recording (a long call can do it): at the next launch what was recorded is
    /// there, under the name it would have had, and it plays.
    func testARecordingSurvivesTheAppClosing() throws {
        let kirtan = try clip("iPmq5zZn4g8", from: 0, to: 120)
        launch(["-ABClearRecordings", "-ABListenFile", kirtan.path])
        app.buttons["home.findByListening"].tap()
        let download = app.buttons["Download"]
        if download.waitForExistence(timeout: 3) { download.tap() }
        let record = app.buttons["listen.record.likely"]
        XCTAssertTrue(record.waitForExistence(timeout: 180))
        record.tap()
        XCTAssertTrue(app.staticTexts["record.clock"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 10)
        app.terminate()                             // killed, as iOS does it: nothing is finished or closed
        launch()
        let row = app.buttons["home.recordings"]
        XCTAssertTrue(row.waitForExistence(timeout: 20), "the recording is there")
        row.tap()
        let first = app.buttons["recordings.row"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(first.label.contains("Kirtan, "), "under the name it would have had, not: \(first.label)")
        waitForTheLines()
        keep("1 Saved at the next launch")
        first.tap()
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 30), "and it plays, with its lines")
        keep("2 Playing")
    }

    /// No room left as a recording is saved: it says so, keeps the recording, and Try again saves it.
    func testASaveThatFailsKeepsTheRecording() throws {
        let kirtan = try clip("iPmq5zZn4g8", from: 0, to: 120)
        launch(["-ABListenFile", kirtan.path, "-ABFailFirstSave"])
        app.buttons["home.findByListening"].tap()
        let download = app.buttons["Download"]
        if download.waitForExistence(timeout: 3) { download.tap() }
        let record = app.buttons["listen.record.likely"]
        XCTAssertTrue(record.waitForExistence(timeout: 180))
        record.tap()
        XCTAssertTrue(app.staticTexts["record.clock"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 3)
        app.buttons["Finish"].tap()
        XCTAssertTrue(app.staticTexts["This couldn't be saved. Try again."].waitForExistence(timeout: 5))
        keep("1 Not saved")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Keep recording"].waitForExistence(timeout: 5) || app.staticTexts["Delete this recording?"].exists, "closing asks first")
        if app.buttons["Keep recording"].exists { app.buttons["Keep recording"].tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap() }
        app.buttons["Try again"].tap()
        XCTAssertTrue(app.textFields["record.name"].waitForExistence(timeout: 5), "saved the second time")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'sec, Ang 201'")).firstMatch.exists, "all of it")
        keep("2 Saved")
    }

    /// My recordings: from Home and from the heart, played from the list, renamed and removed.
    func testMyRecordings() throws {
        let kirtan = try clip("8xMlYrj0qx8", from: 40, to: 110)
        launch(["-ABClearRecordings", "-ABDownloadModel", "-ABAddRecording", kirtan.path, "34821", "Mataji"])
        let row = app.buttons["home.recordings"]
        XCTAssertTrue(row.waitForExistence(timeout: 20), "Home has My recordings")
        row.tap()
        let first = app.buttons["recordings.row"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["kept.recordings"].isSelected)
        waitForTheLines()
        keep("1 My recordings")
        app.buttons["kept.favorites"].tap()
        XCTAssertTrue(app.buttons["kept.favorites"].isSelected)
        keep("2 Favorites beside it")
        app.buttons["kept.recordings"].tap()
        app.buttons["recording.menu"].firstMatch.tap()
        app.buttons["Rename"].tap()
        let field = app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText(" and Kaka")
        keep("3 Rename")
        app.alerts.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Mataji and Kaka"].waitForExistence(timeout: 5) || first.label.contains("Mataji and Kaka"), "the new name shows")
        first.tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 8), "it opens on its own screen and plays")
        XCTAssertTrue(litLines.firstMatch.waitForExistence(timeout: 30), "a line lights")
        keep("4 Playing")
        app.buttons["recording.menu"].firstMatch.tap()
        app.buttons["Remove"].tap()
        let remove = app.buttons.matching(NSPredicate(format: "label == 'Remove'")).firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        keep("5 Remove asks")
        remove.tap()
        XCTAssertTrue(app.staticTexts["No recordings yet"].waitForExistence(timeout: 8), "back at the list, and it's gone")
        keep("6 Empty")
    }

    /// From a page: touch and hold a line, Record this shabad, and it waits for Start. Closing makes nothing.
    func testRecordingFromAPageWaitsForStart() throws {
        launch(["-ABClearRecordings", "-ABOpen", "line:34821"])
        let line = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'gurbani.line' AND label CONTAINS 'taatee vaau'")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 20))
        line.press(forDuration: 1.2)
        let record = app.buttons["Record this shabad"]
        XCTAssertTrue(record.waitForExistence(timeout: 5), "the line's menu has Record this shabad")
        keep("1 The menu")
        record.tap()
        XCTAssertTrue(app.staticTexts["Tap Start when they begin."].waitForExistence(timeout: 5), "it waits")
        XCTAssertFalse(app.staticTexts["record.clock"].exists, "nothing is recorded yet")
        XCTAssertTrue(app.buttons["Start"].exists && app.buttons["Choose a recording"].exists)
        keep("2 Waiting for Start")
        app.buttons["Close"].tap()
        XCTAssertTrue(line.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["recording.card"].exists)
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

    /// A search with very many results stops at 200 lines and says so at the end of the list.
    func testALongResultListSaysItStops() throws {
        try simulatorOnly()             // typing, as above
        launch(["-searchMode", "firstLetters"])
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        field.typeText("s")
        XCTAssertTrue(app.staticTexts["Ang 1"].firstMatch.waitForExistence(timeout: 15), "results show")
        field.typeText("\n")               // the keyboard goes, where the Simulator shows one: the swipes would land on it
        let note = app.staticTexts["Showing the first 200 lines. Type more to see fewer."]
        // On screen, and clear of the search box: at the bottom on iPhone, at the top on iPad.
        let box = app.buttons["search.listen"].frame
        let bottom = box.minY > app.frame.midY ? box.minY : app.frame.maxY
        for _ in 0..<60 where !(note.exists && note.frame.maxY < bottom) { app.swipeUp(velocity: .fast) }
        XCTAssertTrue(note.exists && note.frame.maxY < bottom, "the end of the list says it stopped, where it can be read")
        keep("The end of a long list")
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
                    // On iPad, Find by listening is a panel over Home. The audit sees Home's texts behind it, which
                    // VoiceOver rightly can't reach. The panel's own are checked below (Dec 30).
                    if screen == "Find by listening", UIDevice.current.userInterfaceIdiom == .pad,
                       issue.auditType == .elementDetection, issue.element == nil { return true }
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
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'near the kirtan'")).firstMatch.exists, "VoiceOver reaches the panel's words")
            XCTAssertTrue(app.buttons["Stop"].exists, "and its button")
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
