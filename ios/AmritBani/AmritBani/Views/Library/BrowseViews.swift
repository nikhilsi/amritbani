import SwiftUI

/// The banis in a set, in order, with Play all (spec 3.1, 3.3). The set remembers its own place (spec 3.4).
struct SetView: View {
    let set: BaniSet
    let dataService: DataService
    let theme: AppTheme
    let settings: AppSettings
    let playback: PlaybackService
    let navigate: (Route) -> Void

    private var place: SetPlace? { playback.places.place(forSet: set.key) }
    /// Where Continue picks up, by the playlist at the length now chosen (step 6 review, finding 7).
    private var continuePoint: (index: Int, fromPlace: Bool)? {
        guard let place else { return nil }
        return PlaybackLogic.continueIndex(savedBani: place.baniId, setBanis: set.banis, playlistBanis: playlist.map(\.baniId))
    }
    private var isPlaying: Bool { playback.setKey == set.key && playback.isPlaying }
    private var playlist: [PlaybackService.Item] {
        dataService.playlist(forSet: set, length: settings.traditionLength, voices: settings.voice(forBani:))
    }

    var body: some View {
        List {
            if !playlist.isEmpty {
                Section {
                    if isPlaying, let now = playback.now {
                        Button { navigate(.setPlayer(set.key, nil)) } label: {
                            Label("Playing: \(now.title)", systemImage: "speaker.wave.2.fill")
                        }
                    } else if let point = continuePoint {
                        Button { play(fromPlace: true) } label: {
                            Label("Continue: \(playlist[point.index].title)", systemImage: "play.circle.fill")
                        }
                        Button { play(fromPlace: false) } label: {
                            Label("Start over", systemImage: "arrow.counterclockwise")
                        }
                    } else {
                        Button { play(fromPlace: false) } label: {
                            Label("Play all", systemImage: "play.circle.fill")
                        }
                    }
                }
                .font(.headline)
                .foregroundStyle(theme.accentColor)
                .listRowBackground(theme.cardBackgroundColor)
            } else if dataService.audio != nil {
                // No reciter has this set at the chosen length (breaker finding 5).
                Section {
                    Text("No recording at this length")
                        .foregroundStyle(theme.secondaryTextColor)
                }
                .listRowBackground(theme.cardBackgroundColor)
            }
            Section {
                ForEach(set.banis, id: \.self) { id in
                    NavigationLink(value: Route.setPlayer(set.key, id)) {
                        HStack {
                            BaniRow(summary: dataService.baniSummary(id: id), theme: theme)
                            Spacer()
                            if playback.setKey == set.key && playback.now?.baniId == id {
                                Image(systemName: "speaker.wave.2.fill").foregroundStyle(theme.accentColor)
                            }
                        }
                    }
                }
            }
            .listRowBackground(theme.cardBackgroundColor)
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .screenTitle(set.displayName, theme: theme)
    }

    /// Play the whole set, from its saved place or from the top, and open its player.
    private func play(fromPlace: Bool) {
        guard let audio = dataService.audio else { return }
        let items = playlist
        guard !items.isEmpty else { return }
        var at = 0, startAt = 0.0
        // The set may be loaded and moved while paused: Continue goes on from there, not from the last saved place.
        if fromPlace, playback.setKey == set.key { playback.saveNow() }
        if fromPlace, let place, let point = continuePoint {
            at = point.index
            if point.fromPlace {
                startAt = PlaybackLogic.resumeTime(place: place.place, track: items[at].track.track, entries: items[at].entries)
            }
        } else {
            playback.places.clear(forSet: set.key)
        }
        playback.load(items: items, at: at, setKey: set.key, setName: set.displayName, baseURL: audio.baseUrl,
                      startAt: startAt, autoplay: true)
        navigate(.setPlayer(set.key, nil))
    }
}

/// A set's player: the bani playing in the set, with the reader and player bar. When the set moves on to
/// its next bani, this follows, unless Follow is off for reading ahead (spec 3.3).
struct SetPlayerView: View {
    let set: BaniSet
    let library: LibraryData
    let dataService: DataService
    let theme: AppTheme
    let settings: AppSettings
    let playback: PlaybackService

    @State private var shown: Int
    @AppStorage("followAlong") private var follow = true
    @State private var sharing: ShareItem?
    @State private var options: ReadingOptions?
    /// Opened at a bani chosen in the set's list: after the set has ended, Play plays that one.
    @State private var chosen: Bool
    /// The set moved to another bani while a family recording or a lesson was open over this one.
    @State private var missedMove = false

    init(set: BaniSet, startBani: Int?, library: LibraryData, dataService: DataService, theme: AppTheme,
         settings: AppSettings, playback: PlaybackService) {
        self.set = set
        self.library = library
        self.dataService = dataService
        self.theme = theme
        self.settings = settings
        self.playback = playback
        let playingHere = playback.setKey == set.key ? playback.now?.baniId : nil
        // The saved bani, or the next one with a recording when it has none at this length, as the set
        // screen's Continue plays (re-review, finding 3).
        var saved = playback.places.place(forSet: set.key)?.baniId
        if let bani = saved {
            let playable = PlaybackLogic.playlist(banis: set.banis, length: settings.traditionLength.rawValue, voices: [:], in: dataService.tracks).map(\.bani)
            saved = PlaybackLogic.continueIndex(savedBani: bani, setBanis: set.banis, playlistBanis: playable).map { playable[$0.index] } ?? bani
        }
        _chosen = State(initialValue: startBani != nil)
        _shown = State(initialValue: startBani ?? playingHere ?? saved ?? set.banis.first ?? 0)
    }

    var body: some View {
        BaniReaderView(baniId: shown, library: library, dataService: dataService, theme: theme,
                       settings: settings, playback: playback, set: set, shareHost: $sharing, optionsHost: $options)
            .id(shown)
            .onAppear {
                // Only the bani that's loaded: another one, opened and not played, leaves the set ready to start over.
                // Once: coming back from another screen isn't choosing it again.
                if chosen, playback.setKey == set.key, playback.now?.baniId == shown { playback.keepPlace() }
                chosen = false
            }
            .sheet(item: $sharing) { ShareSheet(item: $0) }
            .sheet(item: $options) { ReadingOptionsSheet(library: library, settings: settings, options: $0, theme: theme) }
            .onChange(of: playback.now?.baniId) { _, _ in if follow { showPlaying() } }
            // Turning Follow back on goes to the bani being recited, which may have moved on while it was off
            // (#712 review, finding 1).
            .onChange(of: follow) { _, on in if on { showPlaying() } }
            // Next, Previous or the lock screen moved to another bani: follow even with Follow off, or the
            // screen stays on a bani whose controls are off (step 6 review, finding 5).
            .onChange(of: playback.jumps) { _, _ in showPlaying() }
            // A family recording or a lesson closed: catch up with the set, only if it moved on meanwhile and is
            // still playing. A recording pauses it, and the screen then stays on the bani recorded.
            .onChange(of: playback.isHeld) { _, held in
                guard !held, missedMove else { return }
                missedMove = false
                if playback.isPlaying { showPlaying() }
            }
    }

    /// Goes to the bani of this set that's playing. Not under an open family recording or lesson: changing the
    /// reader would close it (PlaybackService.isHeld).
    private func showPlaying() {
        guard playback.setKey == set.key, let bani = playback.now?.baniId, set.banis.contains(bani) else { return }
        guard !playback.isHeld else {
            missedMove = true
            return
        }
        shown = bani
    }
}

/// Every bani, in the library file's groups (spec 3.1).
struct BaniListView: View {
    let library: LibraryData
    let dataService: DataService
    let theme: AppTheme

    var body: some View {
        List {
            ForEach(library.baniGroups) { group in
                Section {
                    ForEach(group.banis, id: \.self) { id in
                        NavigationLink(value: Route.bani(id)) {
                            BaniRow(summary: dataService.baniSummary(id: id), theme: theme)
                        }
                    }
                } header: {
                    Text(localizedName(group.name))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.accentColor)
                        .textCase(nil)
                }
                .listRowBackground(theme.cardBackgroundColor)
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .screenTitle("Banis", theme: theme)
    }
}

/// A bani's English name with its Gurmukhi name under it (spec 3.1: English first for names).
struct BaniRow: View {
    let summary: BaniSummary?
    let theme: AppTheme

    @ScaledMetric(relativeTo: .subheadline) private var gurmukhiSize: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(summary?.name ?? "")
                .font(.headline)
                .foregroundStyle(theme.primaryTextColor)
            if !AppLanguage.isPunjabi, let g = summary?.g {      // in Punjabi the name above is already Gurmukhi
                Text(ReaderLogic.displayGurmukhi(g))
                    .font(GurmukhiFont.font(size: gurmukhiSize))
                    .foregroundStyle(theme.secondaryTextColor)
            }
        }
        .padding(.vertical, 2)
    }
}

/// Sri Guru Granth Sahib Ji by raag section, with a way to jump to any ang (spec 3.1).
struct RaagListView: View {
    let library: LibraryData
    let dataService: DataService
    let settings: AppSettings
    let playback: PlaybackService
    let theme: AppTheme
    let navigate: (Route) -> Void

    @State private var showGoTo = false
    @ScaledMetric(relativeTo: .subheadline) private var gurmukhiSize: CGFloat = 16

    var body: some View {
        List {
            BookPlaySection(source: "G", dataService: dataService, settings: settings, playback: playback, theme: theme, navigate: navigate)
            Section {
                Button {
                    showGoTo = true
                } label: {
                    Label("Go to an ang", systemImage: "number")
                        .font(.headline)
                        .foregroundStyle(theme.accentColor)
                }
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                ForEach(library.raags) { raag in
                    NavigationLink(value: Route.raag(raag.id)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(raag.name)
                                    .font(.headline)
                                    .foregroundStyle(theme.primaryTextColor)
                                if !AppLanguage.isPunjabi {
                                    Text(ReaderLogic.displayGurmukhi(raag.g ?? ""))
                                        .font(GurmukhiFont.font(size: gurmukhiSize))
                                        .foregroundStyle(theme.secondaryTextColor)
                                }
                            }
                            Spacer()
                            Text(angsLabel(raag.angRange))
                                .font(.caption)
                                .foregroundStyle(theme.secondaryTextColor)
                        }
                    }
                }
            }
            .listRowBackground(theme.cardBackgroundColor)
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .screenTitle(String(localized: "Sri Guru Granth Sahib Ji"), theme: theme)
        .goToPageAlert(isPresented: $showGoTo, source: "G", navigate: navigate)
    }
}

/// The angs of one raag section, as a grid of numbers (spec 3.1).
struct RaagView: View {
    let raag: Raag
    let theme: AppTheme

    @ScaledMetric(relativeTo: .title3) private var gurmukhiSize: CGFloat = 22

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text(raag.name)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(theme.primaryTextColor)
                    if !AppLanguage.isPunjabi {
                        Text(ReaderLogic.displayGurmukhi(raag.g ?? ""))
                            .font(GurmukhiFont.font(size: gurmukhiSize))
                            .foregroundStyle(theme.secondaryTextColor)
                    }
                    Text(angsLabel(raag.angRange))
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                .multilineTextAlignment(.center)
                .padding(.top, 12)
                PageGrid(source: "G", range: raag.angRange, theme: theme)
            }
            .padding()
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(theme.backgroundColor)
        .screenTitle(raag.name.isEmpty ? String(localized: "Raag") : raag.name, theme: theme)
    }
}

/// The pages of one Dasam Granth composition, as a grid of numbers (spec 3.1).
struct DasamCompositionView: View {
    let composition: DasamComposition
    let range: ClosedRange<Int>
    let theme: AppTheme

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text(composition.displayName)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(theme.primaryTextColor)
                    Text(pagesLabel(range))
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                .multilineTextAlignment(.center)
                .padding(.top, 12)
                PageGrid(source: "D", range: range, theme: theme)
            }
            .padding()
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(theme.backgroundColor)
        .screenTitle(composition.displayName, theme: theme)
    }
}

/// A grid of ang or page numbers. Cells grow with the phone's text size.
struct PageGrid: View {
    let source: String
    let range: ClosedRange<Int>
    let theme: AppTheme

    @ScaledMetric(relativeTo: .body) private var cellWidth: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var cellHeight: CGFloat = 44

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: cellWidth), spacing: 10)], spacing: 10) {
            ForEach(Array(range), id: \.self) { n in
                NavigationLink(value: Route.page(source, n)) {
                    Text(verbatim: String(n))
                        .font(.body.monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: cellHeight)
                        .background(theme.cardBackgroundColor)
                        .foregroundStyle(theme.primaryTextColor)
                        .cornerRadius(8)
                }
                .accessibilityLabel(source == "G" ? String(localized: "Ang \(String(n))") : String(localized: "Page \(String(n))"))
            }
        }
    }
}

/// The Dasam Granth by composition, with a way to jump to any page (spec 3.1). "Further compositions"
/// (page 1428) lists its three compositions as banis.
struct DasamView: View {
    let library: LibraryData
    let dataService: DataService
    let settings: AppSettings
    let playback: PlaybackService
    let theme: AppTheme
    let navigate: (Route) -> Void

    @State private var showGoTo = false

    private var compositions: [DasamComposition] { library.dasamCompositions.filter { $0.banis == nil } }
    private var further: DasamComposition? { library.dasamCompositions.first { $0.banis != nil } }

    var body: some View {
        List {
            BookPlaySection(source: "D", dataService: dataService, settings: settings, playback: playback, theme: theme, navigate: navigate)
            Section {
                Button {
                    showGoTo = true
                } label: {
                    Label("Go to a page", systemImage: "number")
                        .font(.headline)
                        .foregroundStyle(theme.accentColor)
                }
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                ForEach(compositions) { composition in
                    let range = ReaderLogic.pages(of: composition, in: library.dasamCompositions)
                    NavigationLink(value: Route.dasamComposition(composition.page)) {
                        HStack {
                            Text(composition.displayName)
                                .font(.headline)
                                .foregroundStyle(theme.primaryTextColor)
                            Spacer()
                            Text(pagesLabel(range))
                                .font(.caption)
                                .foregroundStyle(theme.secondaryTextColor)
                        }
                    }
                }
            }
            .listRowBackground(theme.cardBackgroundColor)

            if let further, let banis = further.banis {
                Section {
                    ForEach(banis, id: \.self) { id in
                        NavigationLink(value: Route.bani(id)) {
                            BaniRow(summary: dataService.baniSummary(id: id), theme: theme)
                        }
                    }
                } header: {
                    Text(verbatim: String(localized: "\(further.displayName), page \(String(further.page))"))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.accentColor)
                        .textCase(nil)
                }
                .listRowBackground(theme.cardBackgroundColor)
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .screenTitle(String(localized: "Dasam Granth"), theme: theme)
        .goToPageAlert(isPresented: $showGoTo, source: "D", navigate: navigate)
    }
}

func pagesLabel(_ range: ClosedRange<Int>) -> String {
    range.lowerBound == range.upperBound ? String(localized: "Page \(String(range.lowerBound))") : String(localized: "Pages \(String(range.lowerBound)) to \(String(range.upperBound))")
}

func angsLabel(_ range: ClosedRange<Int>) -> String {
    range.lowerBound == range.upperBound ? String(localized: "Ang \(String(range.lowerBound))") : String(localized: "Angs \(String(range.lowerBound)) to \(String(range.upperBound))")
}

/// Asks for an ang or page number and opens it.
private struct GoToPageAlert: ViewModifier {
    @Binding var isPresented: Bool
    let source: String
    let navigate: (Route) -> Void

    @State private var text = ""

    private var last: Int { ReaderLogic.pageCount[source] ?? 1 }
    /// The number typed, when the book has it.
    private var number: Int? {
        // Digits in any script, since a Punjabi or Hindi keyboard may type ੧੪੩ or १४३.
        let digits = text.trimmingCharacters(in: .whitespaces).map(\.wholeNumberValue)
        guard !digits.isEmpty, digits.count <= 4, digits.allSatisfy({ $0.map { $0 < 10 } ?? false }) else { return nil }
        let typed = digits.reduce(0) { $0 * 10 + ($1 ?? 0) }
        return (1...last).contains(typed) ? typed : nil
    }

    func body(content: Content) -> some View {
        content.alert(source == "G" ? "Go to an ang" : "Go to a page", isPresented: $isPresented) {
            TextField(String(localized: "1 to \(String(last))"), text: $text)
                // iPad shows the number pad as a pop-up over the box, and the first tap on Open only closed the pop-up.
                .keyboardType(UIDevice.current.userInterfaceIdiom == .pad ? .numbersAndPunctuation : .numberPad)
            Button("Open") {
                if let number { navigate(.page(source, number)) }
                text = ""
            }
            .disabled(number == nil)        // gray until the book has that ang or page (Nikhil, Dec 28)
            .tint(number == nil ? .gray : nil)      // the app's tint keeps a disabled button in full color
            Button("Cancel", role: .cancel) { text = "" }
        } message: {
            Text(source == "G" ? "Sri Guru Granth Sahib Ji has 1430 angs." : "The Dasam Granth has 1428 pages.")
        }
    }
}

extension View {
    func goToPageAlert(isPresented: Binding<Bool>, source: String, navigate: @escaping (Route) -> Void) -> some View {
        modifier(GoToPageAlert(isPresented: isPresented, source: source, navigate: navigate))
    }
}

/// Play all and Continue for a whole book (spec 3.3, 3.4): a Sehaj Paath stretched over weeks. There's no
/// Start over here: "Play from Ang 1" plays from the top, and the saved place moves only as that plays.
struct BookPlaySection: View {
    let source: String
    let dataService: DataService
    let settings: AppSettings
    let playback: PlaybackService
    let theme: AppTheme
    let navigate: (Route) -> Void

    private var key: String { PlaybackLogic.bookKey(source: source) }
    private var book: BookAudio? { dataService.bookAudio(source: source, voiceId: settings.preferredVoices[key]) }
    /// The Sehaj Paath's place, kept apart from the book's (Nikhil, Nov 29).
    private var place: Place? { playback.places.place(forSet: PlaybackLogic.sehajKey(source: source))?.place }
    private func page(ofLine id: Int?) -> Int? { id.flatMap { dataService.index?.locate($0)?.page } }
    private func pageName(_ n: Int) -> String { source == "G" ? String(localized: "Ang \(String(n))") : String(localized: "page \(String(n))") }
    private var bookName: String { source == "G" ? String(localized: "Sri Guru Granth Sahib Ji") : String(localized: "Dasam Granth") }

    @State private var confirmRestart = false
    @State private var restartFrom = 1

    var body: some View {
        if book != nil {
            Section {
                if playback.setKey == key, playback.isPlaying {
                    // The page playing; before a recording's first line, the saved place's (review, finding 1).
                    let n = page(ofLine: playback.playingLineId) ?? place.flatMap { dataService.page(of: $0, source: source) } ?? 1
                    Button { navigate(.page(source, n)) } label: {
                        Label(String(localized: "Playing: \(pageName(n))"), systemImage: "speaker.wave.2.fill")
                    }
                } else if let place, let n = dataService.page(of: place, source: source) {
                    Button { play(fromPlace: true, page: n) } label: {
                        Label(String(localized: "Continue Sehaj Paath: \(pageName(n))"), systemImage: "play.circle.fill")
                    }
                    Button {
                        // Ask first: one tap would move a weeks-long Sehaj Paath back to the start (breaker
                        // finding 3, Nikhil's OK).
                        if n > 1 {
                            restartFrom = n
                            confirmRestart = true
                        } else {
                            play(fromPlace: false, page: 1)
                        }
                    } label: {
                        Label(String(localized: "Play from \(pageName(1))"), systemImage: "arrow.counterclockwise")
                    }
                } else {
                    Button { play(fromPlace: false, page: 1) } label: {
                        Label("Play all", systemImage: "play.circle.fill")
                    }
                }
            }
            .font(.headline)
            .foregroundStyle(theme.accentColor)
            .listRowBackground(theme.cardBackgroundColor)
            .confirmationDialog(String(localized: "Start again from \(pageName(1))?"), isPresented: $confirmRestart, titleVisibility: .visible) {
                Button(String(localized: "Start from \(pageName(1))")) { play(fromPlace: false, page: 1) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(String(localized: "Your Sehaj Paath is at \(pageName(restartFrom)). This moves it to \(pageName(1))."))
            }
        }
    }

    /// Load the whole book at its saved place or its first page, and open that page.
    private func play(fromPlace: Bool, page: Int) {
        guard let book, let audio = dataService.audio else { return }
        let loader: (Int) -> [TimingEntry] = { [dataService] in dataService.timing(track: $0) }
        if fromPlace, playback.setKey == key, playback.isSehaj { playback.saveNow() }
        let resumed = fromPlace ? place.flatMap { PlaybackLogic.resume(place: $0, in: book, entries: loader) } : nil
        guard let at = resumed ?? PlaybackLogic.start(ofPage: page, in: book) else { return }
        playback.load(items: dataService.bookPlaylist(book), at: at.index, setKey: key, setName: bookName,
                      baseURL: audio.baseUrl, startAt: at.seconds, autoplay: true, timing: loader, sehaj: true)
        navigate(.page(source, page))
    }
}
