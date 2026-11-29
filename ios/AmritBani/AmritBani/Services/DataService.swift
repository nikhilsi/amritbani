import Foundation

/// Reads the bundled data (spec 4.1, 4.2). The library and version load at launch, off the main thread.
/// Pages and banis load when they are opened, and stay cached.
@Observable
class DataService {
    private(set) var library: LibraryData?
    private(set) var version: DataVersion?
    private(set) var loadError: String?

    var isLoaded: Bool { library != nil }

    private let dataURL: URL?
    private var pageCache: [String: Page] = [:]
    private var baniCache: [Int: Bani] = [:]

    init() {
        dataURL = Bundle.main.resourceURL?.appendingPathComponent("Data", isDirectory: true)
        Task { await load() }
    }

    @MainActor
    private func load() async {
        guard let dir = dataURL, FileManager.default.fileExists(atPath: dir.appendingPathComponent("library.json").path) else {
            loadError = "The Gurbani data is missing from this build."
            return
        }
        do {
            let (lib, ver) = try await Task.detached(priority: .userInitiated) {
                (try DataService.decode(LibraryData.self, at: dir.appendingPathComponent("library.json")),
                 try DataService.decode(DataVersion.self, at: dir.appendingPathComponent("version.json")))
            }.value
            library = lib
            version = ver
        } catch {
            loadError = "The Gurbani data couldn't be read: \(error.localizedDescription)"
        }
    }

    nonisolated static func decode<T: Decodable>(_ type: T.Type, at url: URL) throws -> T {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(T.self, from: Data(contentsOf: url))
    }

    /// One ang of Sri Guru Granth Sahib Ji ("G") or one page of the Dasam Granth ("D").
    func page(source: String, number: Int) -> Page? {
        let key = "\(source)\(number)"
        if let cached = pageCache[key] { return cached }
        guard let dir = dataURL else { return nil }
        let url = dir.appendingPathComponent("pages/\(source)/\(String(format: "%04d", number)).json")
        guard let page = try? Self.decode(Page.self, at: url) else { return nil }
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

    func baniSummary(id: Int) -> BaniSummary? {
        library?.banis.first { $0.id == id }
    }

    /// Every character in the text, for the font check (spec 3.2, step 2).
    func charset() -> [CharEntry] {
        guard let dir = dataURL else { return [] }
        return (try? Self.decode([CharEntry].self, at: dir.appendingPathComponent("charset.json"))) ?? []
    }
}
