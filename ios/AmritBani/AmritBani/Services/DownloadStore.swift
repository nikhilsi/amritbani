import Foundation

/// Recordings kept on the phone (spec 4.3). The first Play streams from R2 and downloads the track while
/// it plays; starting a set downloads the whole set. Files live in Application Support/Audio, marked to
/// skip iCloud backup, so iOS doesn't purge them the way it can purge Caches. A file counts only when
/// its size matches the catalog's, so a download cut short is never played.
@Observable
final class DownloadStore {
    /// Tracks waiting or downloading now.
    private(set) var downloading: Set<Int> = []
    /// Bumped when a download lands or a file is removed, so screens that show storage refresh.
    private(set) var changes = 0

    private let root: URL
    /// Waiting, in order; one downloads at a time, so a stream playing keeps most of the bandwidth.
    private var waiting: [(track: AudioTrack, url: URL)] = []
    private var active: Int?
    private var task: URLSessionDownloadTask?

    /// Tracks queued in the background session (Settings, Downloads).
    private(set) var queued: Set<Int> = []
    @ObservationIgnored private var background: URLSession!
    @ObservationIgnored private var backgroundDelegate: BackgroundDownloads!

    init() {
        root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Audio", isDirectory: true)
        // The same identifier every launch, so downloads started before the app closed report back here.
        let config = URLSessionConfiguration.background(withIdentifier: "app.amritbani.downloads")
        config.allowsExpensiveNetworkAccess = false     // a whole book is gigabytes: Wi-Fi only
        config.isDiscretionary = false                  // the listener asked for it now
        config.sessionSendsLaunchEvents = true
        backgroundDelegate = BackgroundDownloads(store: self)
        background = URLSession(configuration: config, delegate: backgroundDelegate, delegateQueue: .main)
        background.getAllTasks { [weak self] tasks in
            let ids = Set(tasks.compactMap { BackgroundDownloads.parse($0.taskDescription)?.track })
            Task { @MainActor in self?.queued.formUnion(ids) }
        }
    }

    private func path(for track: AudioTrack) -> URL {
        root.appendingPathComponent(track.file)
    }

    /// The track's file on the phone, when it's fully downloaded.
    func localURL(for track: AudioTrack) -> URL? {
        let url = path(for: track)
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? nil
        return size == track.bytes ? url : nil
    }

    /// Download these tracks, in this order, in place of whatever was waiting: what the listener plays
    /// now is what's worth keeping (re-review, finding 2). Tracks on the phone are skipped. A download
    /// running now carries on only when it's still first; otherwise it stops, and goes back in line if
    /// it's still wanted.
    func download(_ tracks: [AudioTrack], baseURL: String) {
        let wanted = tracks.filter { localURL(for: $0) == nil }.compactMap { t in t.url(base: baseURL).map { (track: t, url: $0) } }
        if let active, wanted.first?.track.track != active {
            task?.cancel()          // its completion clears `active` and starts the next one
        }
        waiting = wanted.filter { $0.track.track != active || task?.state == .canceling }
        downloading = Set(waiting.map(\.track.track) + (active.map { [$0] } ?? []))
        startNext()
    }

    private func startNext() {
        guard active == nil, !waiting.isEmpty else { return }
        let (track, url) = waiting.removeFirst()
        active = track.track
        downloading.insert(track.track)
        let destination = path(for: track)
        let expected = track.bytes
        let task = URLSession.shared.downloadTask(with: url) { [weak self] temporary, response, error in
            // The temporary file is deleted when this returns, so move it here.
            var landed = false
            if let temporary, error == nil, (response as? HTTPURLResponse)?.statusCode == 200,
               let size = try? FileManager.default.attributesOfItem(atPath: temporary.path)[.size] as? Int, size == expected {
                do {
                    let fm = FileManager.default
                    try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                    if fm.fileExists(atPath: destination.path) { try fm.removeItem(at: destination) }
                    try fm.moveItem(at: temporary, to: destination)
                    var values = URLResourceValues()
                    values.isExcludedFromBackup = true
                    var target = destination
                    try target.setResourceValues(values)
                    landed = true
                } catch {
                    landed = false
                }
            }
            let done = landed
            Task { @MainActor in
                guard let self else { return }
                self.active = nil
                self.task = nil
                self.downloading = Set(self.waiting.map(\.track.track))
                if done { self.changes += 1 }
                self.startNext()
            }
        }
        self.task = task
        task.resume()
    }

    // MARK: Whole downloads (spec 3.6): a voice's banis or a whole book, from Settings

    /// Queue every track not on the phone in the background session, which carries on with the app closed.
    func downloadAll(_ tracks: [AudioTrack], baseURL: String) {
        for t in tracks where localURL(for: t) == nil && !queued.contains(t.track) {
            guard let url = t.url(base: baseURL) else { continue }
            let task = background.downloadTask(with: url)
            task.taskDescription = BackgroundDownloads.describe(t)
            task.resume()
            queued.insert(t.track)
        }
    }

    /// Stop queued downloads of these tracks.
    func stopAll(_ tracks: [AudioTrack]) {
        let ids = Set(tracks.map(\.track))
        background.getAllTasks { tasks in
            tasks.filter { BackgroundDownloads.parse($0.taskDescription).map { ids.contains($0.track) } ?? false }.forEach { $0.cancel() }
        }
        queued.subtract(ids)
    }

    /// Stop and delete these tracks' files.
    func removeAll(_ tracks: [AudioTrack]) {
        stopAll(tracks)
        tracks.forEach { try? FileManager.default.removeItem(at: path(for: $0)) }
        changes += 1
    }

    /// Space the phone can give to downloads the listener asked for.
    static var freeBytes: Int64 {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        return (try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? 0
    }

    /// A background download finished: put the file in place when it's whole. Runs on the main queue,
    /// before the system deletes the temporary file.
    fileprivate func landed(_ track: Int, bytes: Int, file: String, at location: URL, status: Int?) {
        queued.remove(track)
        let destination = root.appendingPathComponent(file)
        guard status == 200, let size = try? FileManager.default.attributesOfItem(atPath: location.path)[.size] as? Int, size == bytes else { return }
        do {
            let fm = FileManager.default
            try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: destination.path) { try fm.removeItem(at: destination) }
            try fm.moveItem(at: location, to: destination)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            var target = destination
            try target.setResourceValues(values)
            changes += 1
        } catch {}
    }

    fileprivate func ended(_ track: Int) {
        queued.remove(track)
    }

    func remove(_ track: AudioTrack) {
        try? FileManager.default.removeItem(at: path(for: track))
        changes += 1
    }

    /// Bytes stored for these tracks.
    func bytesStored(_ tracks: [AudioTrack]) -> Int {
        tracks.filter { localURL(for: $0) != nil }.reduce(0) { $0 + $1.bytes }
    }
}

/// The background session's delegate (spec 3.6). The session calls it on the main queue, so the file is
/// moved before its temporary copy goes. A task carries its track, size and file in its description, so a
/// download started before the app closed can still be put in place.
final class BackgroundDownloads: NSObject, URLSessionDownloadDelegate {
    /// iOS's completion for the session's events when it woke the app for them (AppDelegate).
    static var finishEvents: (() -> Void)?
    private weak var store: DownloadStore?

    init(store: DownloadStore) {
        self.store = store
    }

    static func describe(_ t: AudioTrack) -> String { "\(t.track) \(t.bytes) \(t.file)" }

    static func parse(_ description: String?) -> (track: Int, bytes: Int, file: String)? {
        let parts = (description ?? "").split(separator: " ", maxSplits: 2).map(String.init)
        guard parts.count == 3, let track = Int(parts[0]), let bytes = Int(parts[1]) else { return nil }
        return (track, bytes, parts[2])
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let d = Self.parse(downloadTask.taskDescription) else { return }
        store?.landed(d.track, bytes: d.bytes, file: d.file, at: location,
                      status: (downloadTask.response as? HTTPURLResponse)?.statusCode)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let d = Self.parse(task.taskDescription) { store?.ended(d.track) }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        Self.finishEvents?()
        Self.finishEvents = nil
    }
}
