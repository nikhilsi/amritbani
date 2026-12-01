import Foundation

/// Reads the bundled data (spec 4.1, 4.2). The library and version load at launch, off the main thread.
/// Pages and banis load when they are opened, and stay cached.
@Observable
class DataService {
    private(set) var library: LibraryData?
    private(set) var version: DataVersion?
    /// Where every book line lives. Loads at launch with the library.
    private(set) var index: LineIndex?
    /// The recordings (spec 4.3). Nil in a build made before step 4's timings existed.
    private(set) var audio: AudioCatalog?
    private(set) var loadError: String?

    var isLoaded: Bool { library != nil }

    private let dataURL: URL?
    @ObservationIgnored private var pageCache: [String: Page] = [:]
    private var baniCache: [Int: Bani] = [:]
    private var baniOnlyCache: [String: Line]?
    @ObservationIgnored private var bookCache: [String: BookAudio] = [:]
    @ObservationIgnored private var searchTask: Task<SearchLogic?, Never>?
    @ObservationIgnored private var kirtanTask: Task<KirtanSearch?, Never>?
    /// Book indexes that couldn't be read, so they aren't read again on every screen update.
    @ObservationIgnored private var unreadableBooks: Set<String> = []

    init() {
        dataURL = Bundle.main.resourceURL?.appendingPathComponent("Data", isDirectory: true)
        Task { await load() }
    }

    @MainActor
    private func load() async {
        guard let dir = dataURL, FileManager.default.fileExists(atPath: dir.appendingPathComponent("library.json").path) else {
            loadError = String(localized: "The Gurbani data is missing from this build.")
            return
        }
        do {
            let (lib, ver, idx, aud) = try await Task.detached(priority: .userInitiated) {
                (try DataService.decode(LibraryData.self, at: dir.appendingPathComponent("library.json")),
                 try DataService.decode(DataVersion.self, at: dir.appendingPathComponent("version.json")),
                 try DataService.decode(LineIndex.self, at: dir.appendingPathComponent("index.json")),
                 try? DataService.decode(AudioCatalog.self, at: dir.appendingPathComponent("audio.json")))
            }.value
            index = idx
            audio = aud
            #if DEBUG
            // Test aid: launch with "-ABBaseURL <url>" to stream from somewhere else, such as an address
            // that can't answer, to try what happens offline.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-ABBaseURL"), i + 1 < args.count { audio?.baseUrl = args[i + 1] }
            #endif
            version = ver
            library = lib
        } catch {
            loadError = String(localized: "The Gurbani data couldn't be read: \(error.localizedDescription)")
        }
    }

    /// Every recording file this build can play; nil when any list can't be read.
    func listedAudioFiles() async -> Set<String>? {
        guard let dir = dataURL else { return nil }
        return await Task.detached(priority: .utility) { PlaybackLogic.listedFiles(dataDir: dir) }.value
    }

    nonisolated static func decode<T: Decodable>(_ type: T.Type, at url: URL) throws -> T {
        try DataFile.decode(type, at: url)
    }

    /// One ang of Sri Guru Granth Sahib Ji ("G") or one page of the Dasam Granth ("D").
    func page(source: String, number: Int) -> Page? {
        let key = "\(source)\(number)"
        if let cached = pageCache[key] { return cached }
        guard let dir = dataURL else { return nil }
        let url = dir.appendingPathComponent("pages/\(source)/\(String(format: "%04d", number)).json")
        guard let page = try? Self.decode(Page.self, at: url) else { return nil }
        // Keep memory bounded when someone turns through hundreds of pages.
        if pageCache.count >= 60 { pageCache.removeAll(keepingCapacity: true) }
        pageCache[key] = page
        return page
    }

    func bani(id: Int) -> Bani? {
        if let cached = baniCache[id] { return cached }
        guard let dir = dataURL else { return nil }
        let url = dir.appendingPathComponent("banis/\(String(format: "%03d", id)).json")
        guard let bani = try? Self.decode(Bani.self, at: url) else { return nil }
        baniCache[id] = bani
        return bani
    }

    /// A bani's rows at a tradition length (a `TraditionLength.flagIndex`), read off the main thread,
    /// and whether its text varies by length.
    func readerItems(baniId: Int, lengthIndex: Int) async -> (items: [ReaderItem], lengthVaries: Bool)? {
        guard let dir = dataURL, let index else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> ([ReaderItem], Bool)? in
            let baniURL = dir.appendingPathComponent("banis/\(String(format: "%03d", baniId)).json")
            guard let bani = try? DataService.decode(Bani.self, at: baniURL) else { return nil }
            var pages: [String: Page] = [:]
            var baniOnly: [String: Line]?
            func resolve(_ id: Int) -> Line? {
                if id >= ReaderLogic.baniOnlyBase {
                    if baniOnly == nil {
                        baniOnly = try? DataService.decode([String: Line].self, at: dir.appendingPathComponent("bani_only.json"))
                    }
                    return baniOnly?[String(id)]
                }
                guard let place = index.locate(id) else { return nil }
                let key = "\(place.source)\(place.page)"
                if pages[key] == nil {
                    let url = dir.appendingPathComponent("pages/\(place.source)/\(String(format: "%04d", place.page)).json")
                    pages[key] = try? DataService.decode(Page.self, at: url)
                }
                return pages[key]?.lines.first { $0.id == id }
            }
            return (ReaderLogic.items(bani.lines, atLength: lengthIndex, resolve: resolve), ReaderLogic.lengthVaries(bani.lines))
        }.value
    }

    /// A recording's line timings, in time order. Empty when the file is missing.
    func timing(track: Int) -> [TimingEntry] {
        guard let dir = dataURL else { return [] }
        return (try? Self.decode(TrackTiming.self, at: dir.appendingPathComponent("timings/\(track).json")))?.entries ?? []
    }

    /// The recording for a bani at a tradition length, with the voice fallback rule (spec 3.6).
    func recording(forBani id: Int, length: TraditionLength, preferredVoice: Int? = nil) -> (track: AudioTrack, fellBack: Bool)? {
        guard let audio else { return nil }
        return PlaybackLogic.track(forBani: id, length: length.rawValue, preferredVoice: preferredVoice, in: audio.tracks)
    }

    /// One line by ID, from its page or the bani-only lines (the home screen's Continue shows it).
    func line(id: Int) -> Line? {
        if id >= ReaderLogic.baniOnlyBase {
            if baniOnlyCache == nil, let dir = dataURL {
                baniOnlyCache = (try? Self.decode([String: Line].self, at: dir.appendingPathComponent("bani_only.json"))) ?? [:]
            }
            return baniOnlyCache?[String(id)]
        }
        guard let place = index?.locate(id) else { return nil }
        return page(source: place.source, number: place.page)?.lines.first { $0.id == id }
    }

    /// A set's playlist at a length, with each bani's chosen voice (spec 3.3, 3.6).
    func playlist(forSet set: BaniSet, length: TraditionLength, voices: (Int) -> Int?) -> [PlaybackService.Item] {
        guard let audio else { return [] }
        let tracks = PlaybackLogic.playlist(banis: set.banis, length: length.rawValue,
                                            voices: Dictionary(uniqueKeysWithValues: set.banis.compactMap { b in voices(b).map { (b, $0) } }),
                                            in: audio.tracks)
        return tracks.map { t in
            PlaybackService.Item(track: t, baniId: t.bani, title: baniSummary(id: t.bani)?.name ?? String(localized: "Bani"), entries: timing(track: t.track))
        }
    }

    /// The search index, read and prepared off the main thread the first time it's asked for (16 MB,
    /// about a second).
    func searchLogic() async -> SearchLogic? {
        if let searchTask { return await searchTask.value }
        guard let dir = dataURL else { return nil }
        let task = Task.detached(priority: .userInitiated) { () -> SearchLogic? in
            (try? DataService.decode(SearchIndex.self, at: dir.appendingPathComponent("search.json"))).map(SearchLogic.init)
        }
        searchTask = task
        return await task.value
    }

    /// Listen's search over both books (#689), built once off the main thread from kirtan.json: about half a
    /// second on a Mac in an optimized build. Nil when the file can't be read.
    func kirtanSearch() async -> KirtanSearch? {
        if let kirtanTask { return await kirtanTask.value }
        guard let dir = dataURL else { return nil }
        let task = Task.detached(priority: .userInitiated) { () -> KirtanSearch? in
            (try? DataService.decode(KirtanIndexFile.self, at: dir.appendingPathComponent("kirtan.json"))).map(KirtanSearch.init)
        }
        kirtanTask = task
        return await task.value
    }

    // MARK: Whole books (step 8)

    /// The voices for a book ("G" or "D"), the default voice first (spec 3.6).
    func bookVoices(source: String) -> [BookAudioSummary] {
        (audio?.books ?? []).filter { $0.source == source }
            .sorted { ($0.voiceId == PlaybackLogic.defaultBookVoiceId ? 0 : 1, $0.voiceId) < ($1.voiceId == PlaybackLogic.defaultBookVoiceId ? 0 : 1, $1.voiceId) }
    }

    /// A book in the chosen voice, or the default voice when that one isn't there (spec 3.6).
    func bookAudio(source: String, voiceId: Int?) -> BookAudio? {
        // The chosen voice, else the first voice whose index can be read (step 8 review, finding 13).
        let voices = bookVoices(source: source)
        if let chosen = voices.first(where: { $0.voiceId == voiceId }), let book = bookAudio(key: chosen.key) { return book }
        return voices.lazy.compactMap { self.bookAudio(key: $0.key) }.first
    }

    /// A book in one voice, by its key ("sggs-dgs").
    func bookAudio(key: String) -> BookAudio? {
        if let cached = bookCache[key] { return cached }
        guard let dir = dataURL, !unreadableBooks.contains(key) else { return nil }
        guard let book = try? Self.decode(BookAudio.self, at: dir.appendingPathComponent("books/\(key).json")) else {
            unreadableBooks.insert(key)
            return nil
        }
        bookCache[key] = book
        return book
    }

    /// A whole book's playlist: one item per recording, each getting its timings as it comes up.
    func bookPlaylist(_ book: BookAudio) -> [PlaybackService.Item] {
        let name = book.source == "G" ? String(localized: "Sri Guru Granth Sahib Ji") : String(localized: "Dasam Granth")
        return book.recordings.map { PlaybackService.Item(track: AudioTrack(book: book, recording: $0), baniId: 0, title: name, entries: []) }
    }

    /// The page a saved book place is on: its line's page, else the first page of its recording.
    func page(of place: Place, source: String) -> Int? {
        if let id = place.lineId, let p = index?.locate(id) { return p.page }
        for voice in bookVoices(source: source) {
            if let r = bookAudio(key: voice.key)?.recordings.first(where: { $0.track == place.track }) { return r.pages?.first }
        }
        return nil
    }

    /// "Ang 123" or "Dasam Granth, page 45" for a book line, for the lock screen.
    func pageTitle(line id: Int) -> String? {
        guard let place = index?.locate(id) else { return nil }
        return place.source == "G" ? String(localized: "Ang \(String(place.page))") : String(localized: "Dasam Granth, page \(String(place.page))")
    }

    func baniSummary(id: Int) -> BaniSummary? {
        library?.banis.first { $0.id == id }
    }

    /// Every character in the text, for the font check (spec 3.2, step 2).
    func charset() -> [CharEntry] {
        guard let dir = dataURL else { return [] }
        return (try? Self.decode([CharEntry].self, at: dir.appendingPathComponent("charset.json"))) ?? []
    }
}
