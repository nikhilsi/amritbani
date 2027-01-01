import SwiftUI

/// The home screen (spec 3.1, Nikhil's option A after phone test round 5): Continue and today's Hukamnama,
/// then the daily banis by time of day, then the library (all banis and the two books), and the search
/// bar. Favorites and Settings are the heart and the gear at the top right, as on every screen.
struct LibraryView: View {
    let library: LibraryData
    let dataService: DataService
    let themeManager: ThemeManager
    let settings: AppSettings
    let playback: PlaybackService
    let hukamnama: HukamnamaService
    let navigate: (Route) -> Void
    /// Bumped each time the house is tapped: going home also clears a search (review finding 3). Back keeps it.
    var homeResets = 0

    @State private var query = ""
    @State private var searchPresented = false
    @AppStorage("searchMode") private var searchMode: SearchLogic.Mode = .firstLetters
    @State private var searchLogic: SearchLogic?
    @State private var hits: [Int] = []
    /// The search whose results are in `hits`.
    @State private var shownKey = ""
    @State private var debugQueryDone = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ScaledMetric(relativeTo: .largeTitle) private var headingSize: CGFloat = 34
    @ScaledMetric(relativeTo: .title2) private var iconWidth: CGFloat = 30
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    @State private var searchUnavailable = false
    /// Find by listening (#689): opened from its row on Home (#711) or the sound-wave button next to the search choices (#713).
    @State private var findingByListening = false
    @Environment(FamilyVoiceStore.self) private var family

    var theme: AppTheme { themeManager.currentTheme }

    var body: some View {
        List {
            if searching {
                searchResults
            } else {
                Section {
                    header
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }

                // What's now: the place to pick up, and today's Hukamnama (Nikhil's home option A).
                Section {
                    if let book = continueBook {
                        homeRow(Route.page(book.source, book.page)) {
                            HStack(spacing: 12) {
                                Image(systemName: playback.isPlaying && playback.setKey == book.key ? "speaker.wave.2.fill" : "play.circle")
                                    .font(.title2)
                                    .foregroundStyle(theme.accentColor)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Continue")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(theme.accentColor)
                                    Text(verbatim: book.source == "G" ? String(localized: "Sri Guru Granth Sahib Ji, Ang \(String(book.page))") : String(localized: "Dasam Granth, page \(String(book.page))"))
                                        .font(.headline)
                                        .foregroundStyle(theme.primaryTextColor)
                                    Text(book.line.shortText)
                                        .font(.footnote)
                                        .foregroundStyle(theme.secondaryTextColor)
                                        .lineLimit(1)
                                        .accessibilityIdentifier("home.preview")   // a one-line preview, cut short on purpose (#714)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    } else if let id = playback.lastBani, let summary = dataService.baniSummary(id: id) {
                        homeRow(continueRoute(bani: id)) {
                            HStack(spacing: 12) {
                                Image(systemName: playback.isPlaying && playback.now?.baniId == id ? "speaker.wave.2.fill" : "play.circle")
                                    .font(.title2)
                                    .foregroundStyle(theme.accentColor)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(continueSetName.map { "Continue \($0)" } ?? "Continue")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(theme.accentColor)
                                    Text(summary.name)
                                        .font(.headline)
                                        .foregroundStyle(theme.primaryTextColor)
                                    // The line playing while it plays, so the row keeps up, else the saved line.
                                    if let lineId = (playback.now?.baniId == id ? playback.playingLineId : nil) ?? playback.places.place(forBani: id)?.lineId,
                                       let line = dataService.line(id: lineId) {
                                        Text(line.shortText)
                                            .font(.footnote)
                                            .foregroundStyle(theme.secondaryTextColor)
                                            .lineLimit(1)
                                            .accessibilityIdentifier("home.preview")   // a one-line preview, cut short on purpose (#714)
                                    } else if let seconds = playback.places.place(forBani: id)?.seconds, seconds >= 1 {
                                        // A recording with no line timings: the time (step 9 review, finding 11).
                                        Text(String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60))
                                            .font(.footnote)
                                            .foregroundStyle(theme.secondaryTextColor)
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    if let today = hukamnama.current {
                        homeRow(Route.hukamnama) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Hukamnama · \(today.dayName)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(theme.accentColor)
                                if let line = hukamnamaLine(today) {
                                    Text(ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(line.g)))
                                        .font(GurmukhiFont.font(size: 18 * settings.dynamicTypeScale))
                                        .foregroundStyle(theme.primaryTextColor)
                                        .lineLimit(2)
                                        .accessibilityIdentifier("home.preview")   // a one-line preview, cut short on purpose (#714)
                                    if let under = line.lettersUnder {
                                        Text(under)
                                            .font(.footnote)
                                            .foregroundStyle(theme.secondaryTextColor)
                                            .lineLimit(1)
                                            .accessibilityIdentifier("home.preview")   // a one-line preview, cut short on purpose (#714)
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
                .listRowBackground(theme.cardBackgroundColor)

                // Find by listening gets a row of its own, so people know it's there (a tester, Dec 5; Nikhil's
                // option A, #711). The sound-wave button beside the search choices opens it too (#713).
                Section {
                    Button { findingByListening = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "waveform")
                                .font(.title2)
                                .foregroundStyle(theme.accentColor)
                                .frame(minWidth: iconWidth)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Find by listening")
                                    .font(.headline)
                                    .foregroundStyle(theme.primaryTextColor)
                                Text("Hold your phone near kirtan")
                                    .font(.footnote)
                                    .foregroundStyle(theme.secondaryTextColor)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("home.findByListening")
                    // My recordings (#804), once there's one. The list is beside Favorites, behind the heart too.
                    if !family.recordings.isEmpty {
                        homeRow(Route.recordings) {
                            HStack(spacing: 12) {
                                Image(systemName: "mic")
                                    .font(.title2)
                                    .foregroundStyle(theme.accentColor)
                                    .frame(minWidth: iconWidth)          // the two names line up
                                    .accessibilityHidden(true)
                                labelRow(title: String(localized: "My recordings"), detail: String(family.recordings.count))
                            }
                            .padding(.vertical, 2)
                        }
                        .accessibilityIdentifier("home.recordings")
                    }
                }
                .listRowBackground(theme.cardBackgroundColor)

                // The daily banis by time of day, one line each, then the library. No headers or long
                // subtitles, and each book's Browse and Go to live on its own screen (Nikhil's option A).
                Section {
                    ForEach(library.sets) { set in
                        homeRow(Route.set(set.key)) {
                            labelRow(title: set.displayName, detail: setDetail(set))
                        }
                        .accessibilityIdentifier("home.set.\(set.key)")
                    }
                }
                .listRowBackground(theme.cardBackgroundColor)

                Section {
                    homeRow(Route.allBanis) {
                        labelRow(title: String(localized: "All banis"), detail: String(library.banis.count))
                    }
                    .accessibilityIdentifier("home.allBanis")
                    homeRow(Route.raags) {
                        labelRow(title: String(localized: "Sri Guru Granth Sahib Ji"), detail: String(localized: "1430 angs"))
                    }
                    .accessibilityIdentifier("home.granth")
                    homeRow(Route.dasam) {
                        labelRow(title: String(localized: "Dasam Granth"), detail: String(localized: "1428 pages"))
                    }
                    .accessibilityIdentifier("home.dasam")
                }
                .listRowBackground(theme.cardBackgroundColor)
            }
        }
        .listSectionSpacing(.compact)      // the groups close together, so Home fits on one screen
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .task { await hukamnama.refresh() }
        // Search on Home, as in GitaVani: the bar is at the bottom on iPhone with iOS 26 and later, at the
        // top elsewhere (phone test round 4). The three ways to search show from the first tap, next to the
        // field, in place of iOS's scope bar, which was easy to miss at the top and never showed on iPad
        // (phone test round 5, review finding 1).
        .searchable(text: $query, isPresented: $searchPresented, prompt: searchPrompt)
        // Next to the field: above the bar and the keyboard on iPhone; at the top on iPad, whose search field
        // is at the top right and may have a keyboard of its own (navigation re-review, finding 6). By device,
        // not width: a large iPhone turned sideways is wide too (final pass, finding 3).
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if searchPresented && !isPad { searchChoices }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if searchPresented && isPad { searchChoices }
        }
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .task(id: searchKey) { await runSearch() }
        #if DEBUG
        // Test aid: launch with "-ABListen" to open Find by listening.
        .task { if ProcessInfo.processInfo.arguments.contains("-ABListen") { findingByListening = true } }
        #endif
        .sheet(isPresented: $findingByListening) {
            FindByListeningView(dataService: dataService, playback: playback, theme: theme, navigate: navigate)
        }
        // The index loads when the search bar is tapped, not on the first letter (review finding 9).
        .task(id: searchPresented) { if searchPresented { await loadSearchIndex() } }
        .onChange(of: homeResets) {
            query = ""
            searchPresented = false
        }
        // Old results stay only while the words are being changed, not for a new search after the field
        // was cleared (navigation re-review, finding 5).
        .onChange(of: searching) {
            if !searching {
                hits = []
                shownKey = ""
            }
        }
        // The title says you're home (phone test round 4).
        .screenTitle("AmritBani", theme: theme)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { navigate(.help) } label: {
                    Image(systemName: "questionmark.circle")
                }
                .accessibilityLabel("Help")
            }
        }
        .appToolbar(home: false)
        #if DEBUG
        .task {
            // Test aid: launch with "-ABQuery <text>" to search for it ("" opens the bar empty). Once only,
            // not each time Home comes back.
            let args = ProcessInfo.processInfo.arguments
            guard !debugQueryDone, let i = args.firstIndex(of: "-ABQuery"), i + 1 < args.count else { return }
            debugQueryDone = true
            searchPresented = true
            query = args[i + 1]
        }
        #endif
    }

    // MARK: Search (spec 3.1)

    private var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    /// The way and the words searched: a search runs only when these change.
    private var searchKey: String { "\(searchMode.rawValue)|\(query.trimmingCharacters(in: .whitespaces))" }

    /// The three ways to search, with an example of the one chosen (phone test round 5, Nikhil's S1).
    private var searchChoices: some View {
        // An iPhone turned sideways has room for the keyboard and little else, so the example line goes
        // and the box gets tighter there (box review, finding 1).
        let roomy = verticalSizeClass != .compact
        return VStack(spacing: 6) {
            HStack(spacing: 10) {
                Picker("Search by", selection: $searchMode) {
                    Text("First letters").tag(SearchLogic.Mode.firstLetters)
                    Text("Roman").tag(SearchLogic.Mode.roman)
                    Text("English").tag(SearchLogic.Mode.english)
                }
                .pickerStyle(.segmented)
                // Find by listening (#689): another way to find a shabad, so it sits with the ways to search.
                Button { findingByListening = true } label: {
                    Image(systemName: "waveform")      // the same sound wave as the Home row (#713)
                        .font(.title3)
                        .foregroundStyle(theme.accentColor)
                        .frame(minWidth: 44, minHeight: 44)        // a full-size target (review finding 7)
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)   // box review, finding 2
                .accessibilityLabel("Find by listening")
                .accessibilityIdentifier("search.listen")
            }
            if roomy {
                // All three examples take their place and only the chosen one shows, so the box keeps one
                // height when the way to search changes and the results don't jump (box review, finding 3).
                ZStack {
                    ForEach(SearchLogic.Mode.allCases) { mode in
                        Text(searchExample(mode))
                            .opacity(mode == searchMode ? 1 : 0)
                            .accessibilityHidden(mode != searchMode)
                    }
                }
                .font(.footnote)
                .foregroundStyle(theme.secondaryTextColor)
                .multilineTextAlignment(.center)
                // At the largest text sizes the example would fill the box (box review, finding 2).
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, roomy ? 10 : 4)
        // On iPad the field is small, at the top right, so the box sits under it at a width that fits the
        // choices (box review, finding 5).
        .frame(maxWidth: isPad ? 460 : .infinity)
        // One rounded box in the search field's own glass, so the choices read as part of search and not
        // as more of the page (Nikhil, Dec 5).
        .modifier(SearchChoicesBox(theme: theme))
        .padding(.horizontal, 8)
        .padding(.vertical, roomy ? 6 : 2)
        .frame(maxWidth: .infinity, alignment: isPad ? .trailing : .center)
        // The page's color behind the box, down past the search field, so results never show through the
        // gap between the box and the field. iOS 26's safeAreaBar was tried for its fade (box review,
        // finding 6) and let the results show through that gap.
        .background(theme.backgroundColor)
    }

    private func searchExample(_ mode: SearchLogic.Mode) -> String {
        switch mode {
        case .firstLetters: String(localized: "ssnh finds sochai soch na hoviee")
        case .roman: String(localized: "Words as they sound, like waheguru or sat naam")
        case .english: String(localized: "Words from the translation, like true name")
        }
    }

    private var searchPrompt: String {
        switch searchMode {
        case .firstLetters: String(localized: "First letters, like ਸਸਨਹ or ssnh")
        case .roman: String(localized: "Words in Roman letters")
        case .english: String(localized: "English words")
        }
    }

    @ViewBuilder
    private var searchResults: some View {
        if searchUnavailable {
            Text("Search isn't available in this build.")
                .foregroundStyle(theme.secondaryTextColor)
                .listRowBackground(Color.clear)
        } else if hits.isEmpty && shownKey == searchKey {
            Text("No lines found")
                .foregroundStyle(theme.secondaryTextColor)
                .listRowBackground(Color.clear)
        } else if hits.isEmpty {
            // Only before the first results: later searches keep the last results on screen while they run
            // (review finding 2).
            ProgressView()
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
        } else {
            Section {
                ForEach(hits, id: \.self) { id in
                    // A button, so navigate() puts the keyboard away before it opens the line: with the keyboard
                    // still up, iOS switched the search back on after the house (navigation re-review, finding 1).
                    Button {
                        navigate(.line(id))
                    } label: {
                        HStack {
                            LineRow(lineId: id, dataService: dataService, settings: settings, theme: theme)
                            Spacer(minLength: 8)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(theme.secondaryTextColor.opacity(0.6))
                        }
                    }
                }
            }
            .listRowBackground(theme.cardBackgroundColor)
            if hits.count >= SearchLogic.limit {
                Text("Showing the first 200 lines. Type more to see fewer.")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryTextColor)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .listRowBackground(Color.clear)
            }
        }
    }

    /// The index loads once, off the main thread (about a second).
    private func loadSearchIndex() async {
        guard searchLogic == nil else { return }
        searchLogic = await dataService.searchLogic()
        searchUnavailable = searchLogic == nil
    }

    /// Each search waits 200 ms after the last keystroke and runs off the main thread. Coming back to Home
    /// with the same words doesn't search again, so the list keeps its place (review finding 2).
    private func runSearch() async {
        guard searching, searchKey != shownKey else { return }
        await loadSearchIndex()
        try? await Task.sleep(for: .milliseconds(200))
        guard !Task.isCancelled, let logic = searchLogic else { return }
        let key = searchKey, q = query, m = searchMode
        let found = await Task.detached(priority: .userInitiated) { logic.search(q, mode: m).map { logic.ids[$0] } }.value
        guard !Task.isCancelled else { return }
        hits = found
        shownKey = key
    }

    /// The Hukamnama's first line that isn't a heading. Book lines carry no heading mark, so a heading is
    /// told by its words: it names the Guru (ਮਹਲਾ, ਮਃ) or the house (ਘਰੁ), starts with ਰਾਗੁ or ਸਲੋਕ, or
    /// has three words or fewer (step 9 review, finding 7: long headings passed the word count alone).
    private func hukamnamaLine(_ h: HukamnamaService.Hukamnama) -> Line? {
        let lines = h.lineIds.prefix(6).compactMap { dataService.line(id: $0) }
        func isHeading(_ l: Line) -> Bool {
            let words = l.g.split(separator: " ").map(String.init)
            let lettered = words.filter { w in w.unicodeScalars.contains { (0x0A05...0x0A39).contains($0.value) } }
            if lettered.count <= 3 { return true }
            if words.contains(where: { ["ਮਹਲਾ", "ਮਃ", "ਘਰੁ"].contains($0) }) { return true }
            return ["ਰਾਗੁ", "ਸਲੋਕ"].contains { l.g.hasPrefix($0) }
        }
        return lines.first { !isHeading($0) } ?? lines.first
    }

    /// The set the last thing played belonged to, by name, for the Continue row.
    private var continueSetName: String? {
        playback.lastSet.flatMap { key in library.sets.first { $0.key == key }?.displayName }
    }

    /// Continue opens the set's player when the last thing played was in a set, else the bani.
    private func continueRoute(bani: Int) -> Route {
        if let key = playback.lastSet, library.sets.contains(where: { $0.key == key }) { return .setPlayer(key, nil) }
        return .bani(bani)
    }

    /// The whole book played last, with its line and that line's page (spec 3.4): the line playing while
    /// it plays, so the row keeps up, else the saved line (step 8 review, findings 1 and 8).
    private var continueBook: (key: String, source: String, page: Int, line: Line)? {
        guard let key = playback.lastSet, key.hasPrefix("book.") else { return nil }
        let source = String(key.dropFirst("book.".count))
        let playingHere = playback.setKey == key ? playback.playingLineId : nil
        guard let lineId = playingHere ?? playback.places.place(forSet: key)?.place.lineId,
              let place = dataService.index?.locate(lineId), let line = dataService.line(id: lineId) else { return nil }
        return (key, source, place.page, line)
    }

    private var header: some View {
        // The English name is the bar's title just above, so the heading is the Gurmukhi alone (Nikhil,
        // after the navigation review's finding 7).
        // It follows the phone's text size, and VoiceOver skips it: the bar's title already says AmritBani
        // (final pass, findings 1 and 2).
        Text("ਅੰਮ੍ਰਿਤ ਬਾਣੀ")
            .font(GurmukhiFont.font(size: headingSize, weight: 500))
            .foregroundStyle(theme.primaryTextColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .accessibilityHidden(true)
    }

    /// A set's detail: its one bani's name, or how many banis it holds.
    private func setDetail(_ set: BaniSet) -> String {
        guard set.banis.count != 1 else { return dataService.baniSummary(id: set.banis[0])?.name ?? "" }
        return String(localized: "\(set.banis.count) banis")
    }

    /// A Home row that opens a screen. A button, not a NavigationLink, so navigate() puts the keyboard away
    /// before the screen changes: with search open and the keyboard up, iOS turned search back on, empty, after
    /// the house (found by ShirdiVani's search review, Dec 5; testSearchClosesWhenLeavingHome). The chevron
    /// matches the search results'.
    private func homeRow<Label: View>(_ route: Route, @ViewBuilder label: () -> Label) -> some View {
        Button { navigate(route) } label: {
            HStack(spacing: 8) {
                label()
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.secondaryTextColor.opacity(0.6))
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
    }

    /// A name with its detail at the right; at the largest text sizes the detail goes under the name, so
    /// neither squeezes the other (final pass, finding 1).
    @ViewBuilder
    private func labelRow(title: String, detail: String) -> some View {
        let name = Text(verbatim: title).font(.headline).foregroundStyle(theme.primaryTextColor)
        let info = Text(verbatim: detail).font(.caption).foregroundStyle(theme.secondaryTextColor)
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                name
                info
            }
        } else {
            HStack {
                name
                Spacer()
                info
            }
        }
    }
}

/// The box around the search choices: the search field's Liquid Glass on iOS 26 and later, where the field
/// is glass at the bottom; on iOS 17 and 18, the card color with a hairline edge (box review, finding 7).
private struct SearchChoicesBox: ViewModifier {
    let theme: AppTheme

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        } else {
            content
                .background(theme.cardBackgroundColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(theme.secondaryTextColor.opacity(0.25), lineWidth: 0.5))
        }
    }
}
