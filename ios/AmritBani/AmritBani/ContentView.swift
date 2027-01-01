import SwiftUI

/// Where a tap in the app leads.
enum Route: Hashable {
    case settings, help, about, characterCheck, downloads, favorites, hukamnama
    /// My recordings, on the Favorites screen (#804).
    case recordings
    /// A recording of a shabad, on a screen of its own, playing or not.
    case recording(Int, play: Bool)
    /// A book line: its page, scrolled to it (from search, favorites or the Hukamnama).
    case line(Int)
    case set(String)
    /// A set's player, opened on one of its banis (or on the one playing, or its saved place).
    case setPlayer(String, Int?)
    case bani(Int)
    case allBanis
    case raags
    case raag(Int)
    /// A book page: "G" with an ang, or "D" with a Dasam Granth page.
    case page(String, Int)
    case dasam
    /// A Dasam Granth composition's page grid, by its start page.
    case dasamComposition(Int)
}

struct ContentView: View {
    let dataService: DataService
    let themeManager: ThemeManager
    let settings: AppSettings
    let playback: PlaybackService
    let hukamnama: HukamnamaService

    @State private var navigationPath = NavigationPath()
    @State private var homeResets = 0
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var showOnboarding = false
    #if DEBUG
    @State private var debugCard: Line?
    #endif
    @ScaledMetric(relativeTo: .body) private var dynamicTypeBase: CGFloat = 16

    var theme: AppTheme { themeManager.currentTheme }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                if let library = dataService.library {
                    LibraryView(library: library, dataService: dataService, themeManager: themeManager, settings: settings,
                                playback: playback, hukamnama: hukamnama, navigate: navigate, homeResets: homeResets)
                } else if let error = dataService.loadError {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 48))
                            .foregroundStyle(theme.secondaryTextColor)
                        Text("Unable to load")
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundStyle(theme.primaryTextColor)
                        Text(error)
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryTextColor)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                } else {
                    ProgressView("Loading…")
                }
            }
            .navigationDestination(for: Route.self) { route in
                destination(route)
            }
        }
        // Every screen's toolbar can go home, open a screen and see the favorites (phone test round 4).
        .environment(settings)
        .environment(\.goHome, {
            navigationPath = NavigationPath()
            homeResets += 1
        })
        .environment(\.navigateTo, { navigate($0) })
        .tint(theme.accentColor)
        .preferredColorScheme(themeManager.isDarkTheme ? .dark : .light)
        #if DEBUG
        .sheet(item: $debugCard) { line in
            // The image a share sends, scaled to fit.
            if let library = dataService.library,
               let image = ShareItem.make(line: line, place: "Sri Guru Granth Sahib Ji, Ang 81", library: library, settings: settings, theme: theme).image {
                Image(uiImage: image).resizable().scaledToFit().padding()
            }
        }
        #endif
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView {
                hasSeenOnboarding = true
                showOnboarding = false
            }
        }
        .onAppear {
            if !hasSeenOnboarding {
                showOnboarding = true
            }
            settings.dynamicTypeScale = dynamicTypeBase / 16.0
            // The lock screen names the ang or page a whole book is reciting (spec 3.3).
            playback.lineTitle = { [dataService] in dataService.pageTitle(line: $0) }
        }
        .onChange(of: dynamicTypeBase) { _, newValue in
            settings.dynamicTypeScale = newValue / 16.0
        }
        // The voice or length changed while something is loaded: a set rebuilds its playlist (step 6 review,
        // finding 4); a single bani moves to its new recording. From any screen (breaker finding 7).
        .onChange(of: settings.traditionLength) { _, _ in refreshPlaying() }
        .onChange(of: settings.preferredVoices) { _, _ in refreshPlaying() }
        .onChange(of: playback.family.recordings) { _, _ in refreshFamilyTimings() }
        #if DEBUG
        .onChange(of: dataService.isLoaded) { _, loaded in
            // Test aid for debug builds: launch with "-ABOpen <screen>" to open a screen, for screenshots.
            // Screens: character-check, settings, help, about, downloads, recordings, recording:<track>, my-recording (the
            // newest sample), favorites, hukamnama, line:<id>, all-banis, raags, dasam, set:<key>, set-player:<key>,
            // bani:<id>, raag:<id>, page:<G|D>:<number>.
            let args = ProcessInfo.processInfo.arguments
            // "-ABFavorites 3241,3240" sets the favorites; "-ABCard 3240" shows that line's share card.
            if loaded, let f = args.firstIndex(of: "-ABFavorites"), f + 1 < args.count {
                settings.favoriteLines = args[f + 1].split(separator: ",").compactMap { Int($0) }
            }
            if loaded, let c = args.firstIndex(of: "-ABCard"), c + 1 < args.count, let id = Int(args[c + 1]) {
                debugCard = dataService.line(id: id)
            }
            guard loaded, let i = args.firstIndex(of: "-ABOpen"), i + 1 < args.count else { return }
            let parts = args[i + 1].split(separator: ":").map(String.init)
            let route: Route? = switch parts.first {
            case "character-check": .characterCheck
            case "settings": .settings
            case "help": .help
            case "about": .about
            case "downloads": .downloads
            case "recordings": .recordings
            case "recording" where parts.count == 2: Int(parts[1]).map { .recording($0, play: false) }
            case "my-recording": nil                    // the newest sample, once it's made: below
            case "favorites": .favorites
            case "hukamnama": .hukamnama
            case "line" where parts.count == 2: Int(parts[1]).map { .line($0) }
            case "all-banis": .allBanis
            case "raags": .raags
            case "dasam": .dasam
            case "set" where parts.count == 2: .set(parts[1])
            case "set-player" where parts.count == 2: .setPlayer(parts[1], nil)
            case "bani" where parts.count == 2: Int(parts[1]).map { .bani($0) }
            case "raag" where parts.count == 2: Int(parts[1]).map { .raag($0) }
            case "page" where parts.count == 3: Int(parts[2]).map { .page(parts[1], $0) }
            default: nil
            }
            if let route { navigationPath.append(route) }
            if parts.first == "my-recording" {
                Task {
                    for _ in 0..<40 where playback.family.recordings.filter({ $0.shabad != nil }).count < 2 { try? await Task.sleep(for: .milliseconds(200)) }
                    if let r = playback.family.recordings.last(where: { $0.shabad != nil }) { navigationPath.append(Route.recording(r.track, play: false)) }
                }
            }
        }
        #endif
    }

    /// Opens a screen, putting the keyboard away first. With Home's search open and the keyboard still up as
    /// Home went away, iOS turned the search back on, empty, after the house (found by ShirdiVani's search
    /// review, Dec 5). Doing it once the screen had changed was too late there.
    private func navigate(_ route: Route) {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        navigationPath.append(route)
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .settings:
            SettingsView(themeManager: themeManager, settings: settings, library: dataService.library)
                .appToolbar(gear: .none)
        case .help:
            HelpView(theme: theme)
                .appToolbar()
        case .about:
            AboutView(theme: theme, version: dataService.version)
                .appToolbar()
        case .characterCheck:
            CharacterCheckView(dataService: dataService, theme: theme)
                .appToolbar()
        case .downloads:
            DownloadsView(dataService: dataService, downloads: playback.downloads, theme: theme)
                .appToolbar()
        case .favorites, .recordings:
            FavoritesView(dataService: dataService, playback: playback, settings: settings, theme: theme, start: route == .recordings ? .recordings : .favorites)
                .appToolbar(heart: false)
        case .hukamnama:
            if let today = hukamnama.current, let library = dataService.library {
                HukamnamaView(hukamnama: today, note: hukamnama.note, refresh: { await hukamnama.refresh() }, library: library, dataService: dataService,
                              settings: settings, theme: theme)
            }
        default:
            if let library = dataService.library {
                readingDestination(route, library: library)
            }
        }
    }

    /// A family voice's timing finished: the player takes it, if that recording is loaded.
    private func refreshFamilyTimings() {
        playback.takeTimings({ dataService.timing(track: $0) }, tracks: dataService.tracks)
    }

    private func refreshPlaying() {
        guard playback.setKey == nil else {
            refreshSetPlaylist()
            return
        }
        refreshSingleBani()
    }

    /// A bani playing on its own carries on in the recording for the new voice or length, from the same
    /// line. Paused, it loads the new one paused, so the lock screen's Play can't resume the old length.
    /// When no reciter has the new length, it stops and keeps the place (spec 3.4, 3.6).
    private func refreshSingleBani() {
        guard let now = playback.now, now.baniId != 0, let audio = dataService.audio else { return }
        let next = dataService.recording(forBani: now.baniId, length: settings.traditionLength,
                                         preferredVoice: settings.voice(forBani: now.baniId))?.track
        guard next?.track != now.track.track else { return }
        let wasPlaying = playback.isPlaying
        playback.saveNow()
        guard let next else {
            playback.stop()
            return
        }
        let timing = dataService.timing(track: next.track)
        let startAt = playback.places.place(forBani: now.baniId)
            .map { PlaybackLogic.resumeTime(place: $0, track: next.track, entries: timing) } ?? 0
        playback.load(track: next, baseURL: audio.baseUrl, timing: timing, baniId: now.baniId, title: now.title,
                      startAt: startAt, autoplay: wasPlaying)
    }

    private func refreshSetPlaylist() {
        guard let key = playback.setKey, let set = dataService.library?.sets.first(where: { $0.key == key }) else { return }
        playback.replacePlaylist(dataService.playlist(forSet: set, length: settings.traditionLength, voices: settings.voice(forBani:)))
    }

    @ViewBuilder
    private func readingDestination(_ route: Route, library: LibraryData) -> some View {
        switch route {
        case .set(let key):
            if let set = library.sets.first(where: { $0.key == key }) {
                SetView(set: set, dataService: dataService, theme: theme, settings: settings, playback: playback, navigate: navigate)
                    .appToolbar()
            }
        case .setPlayer(let key, let bani):
            if let set = library.sets.first(where: { $0.key == key }) {
                SetPlayerView(set: set, startBani: bani, library: library, dataService: dataService, theme: theme,
                              settings: settings, playback: playback)
            }
        case .bani(let id):
            BaniReaderView(baniId: id, library: library, dataService: dataService, theme: theme, settings: settings, playback: playback)
        case .allBanis:
            BaniListView(library: library, dataService: dataService, theme: theme)
                .appToolbar()
        case .raags:
            RaagListView(library: library, dataService: dataService, settings: settings, playback: playback, theme: theme, navigate: navigate)
                .appToolbar()
        case .raag(let id):
            if let raag = library.raags.first(where: { $0.id == id }) {
                RaagView(raag: raag, theme: theme)
                    .appToolbar()
            }
        case .page(let source, let number):
            PageReaderView(source: source, start: number, library: library, dataService: dataService, theme: theme,
                           settings: settings, playback: playback)
        case .line(let id):
            if let place = dataService.index?.locate(id) {
                PageReaderView(source: place.source, start: place.page, library: library, dataService: dataService, theme: theme,
                               settings: settings, playback: playback, focusLine: id)
            }
        case .recording(let track, let play):
            RecordingView(track: track, autoplay: play, library: library, dataService: dataService, theme: theme, settings: settings, playback: playback)
        case .dasam:
            DasamView(library: library, dataService: dataService, settings: settings, playback: playback, theme: theme, navigate: navigate)
                .appToolbar()
        case .dasamComposition(let start):
            if let composition = library.dasamCompositions.first(where: { $0.page == start }) {
                DasamCompositionView(composition: composition,
                                     range: ReaderLogic.pages(of: composition, in: library.dasamCompositions), theme: theme)
                    .appToolbar()
            }
        default:
            EmptyView()
        }
    }
}
