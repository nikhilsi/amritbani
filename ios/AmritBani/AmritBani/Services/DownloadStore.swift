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

    /// Tracks queued in the background session (Settings, Downloads), and their bytes.
    private(set) var queued: Set<Int> = []
    private(set) var queuedBytes = 0
    /// The background tasks running, by task identifier: (track, bytes). Keyed by task, not track, so a
    /// late report from a stopped task can't clear a newer one (downloads review, findings 1 and 5).
    @ObservationIgnored private var bulkTasks: [Int: (track: Int, bytes: Int)] = [:]
    /// Tracks whose tasks are being made, shown as queued until they are.
    @ObservationIgnored private var starting: [Int: Int] = [:]
    /// Tasks that ended or were stopped this run: a stale listing or a late file can't bring them back.
    @ObservationIgnored private var bulkDone: Set<Int> = []
    /// Whether each track's file is whole on the phone, checked once (downloads review, finding 4).
    @ObservationIgnored private var localKnown: [Int: Bool] = [:]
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
        refreshQueued()
    }

    /// Rebuild the queued list from the session: only tasks still running or waiting, less any that
    /// ended here. A task that finished while the app was closed is listed as completed before its report
    /// arrives, and must not stay queued (downloads review, finding 1).
    func refreshQueued() {
        background.getAllTasks { [weak self] tasks in
            let live = tasks.filter { $0.state == .running || $0.state == .suspended }.compactMap { t in
                BackgroundDownloads.parse(t.taskDescription).map { (id: t.taskIdentifier, track: $0.track, bytes: $0.bytes) }
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.bulkTasks = [:]
                for t in live where !self.bulkDone.contains(t.id) { self.bulkTasks[t.id] = (t.track, t.bytes) }
                self.publishQueued()
            }
        }
    }

    private func publishQueued() {
        let tracks = Set(bulkTasks.values.map(\.track)).union(starting.keys)
        if tracks != queued { queued = tracks }
        queuedBytes = bulkTasks.values.reduce(0) { $0 + $1.bytes } + starting.values.reduce(0, +)
    }

    private func path(for track: AudioTrack) -> URL {
        root.appendingPathComponent(track.file)
    }

    /// The track's file on the phone, when it's fully downloaded.
    func localURL(for track: AudioTrack) -> URL? {
        let url = path(for: track)
        if let known = localKnown[track.track] { return known ? url : nil }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? nil
        localKnown[track.track] = size == track.bytes
        return size == track.bytes ? url : nil
    }

    /// Download these tracks, in this order, in place of whatever was waiting: what the listener plays
    /// now is what's worth keeping (re-review, finding 2). Tracks on the phone are skipped. A download
    /// running now carries on only when it's still first; otherwise it stops, and goes back in line if
    /// it's still wanted.
    func download(_ tracks: [AudioTrack], baseURL: String) {
        // Tracks the background session is already fetching are left to it (downloads review, finding 5).
        let wanted = tracks.filter { localURL(for: $0) == nil && !queued.contains($0.track) }
            .compactMap { t in t.url(base: baseURL).map { (track: t, url: $0) } }
        if let active, wanted.first?.track.track != active {
            task?.cancel()          // its completion clears `active` and starts the next one
        }
        waiting = wanted.filter { $0.track.track != active || task?.state == .canceling }
        downloading = Set(waiting.map(\.track.track) + (active.map { [$0] } ?? []))
        startNext()
    }

    /// The share of a track downloaded so far, while it's the one downloading now.
    func progress(for track: AudioTrack) -> Double? {
        guard active == track.track, let task else { return nil }
        return task.progress.fractionCompleted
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
                if done {
                    self.localKnown[track.track] = true
                    self.changes += 1
                }
                self.startNext()
            }
        }
        self.task = task
        task.resume()
    }

    // MARK: Whole downloads (spec 3.6): a voice's banis or a whole book, from Settings

    /// Queue every track not on the phone in the background session, which carries on with the phone
    /// locked. The tasks are made off the main thread: a whole book is 1,430 of them, about 2 seconds
    /// (downloads review, finding 3).
    func downloadAll(_ tracks: [AudioTrack], baseURL: String) {
        let todo = tracks.filter { localURL(for: $0) == nil && !queued.contains($0.track) && $0.track != active }
            .compactMap { t in t.url(base: baseURL).map { (url: $0, description: BackgroundDownloads.describe(t), track: t.track, bytes: t.bytes) } }
        guard !todo.isEmpty else { return }
        todo.forEach { starting[$0.track] = $0.bytes }
        publishQueued()
        let session = background!
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let made = todo.map { item -> (id: Int, track: Int, bytes: Int) in
                let task = session.downloadTask(with: item.url)
                task.taskDescription = item.description
                task.resume()
                return (task.taskIdentifier, item.track, item.bytes)
            }
            DispatchQueue.main.async {
                guard let self else { return }
                for m in made {
                    self.starting[m.track] = nil
                    if !self.bulkDone.contains(m.id) { self.bulkTasks[m.id] = (m.track, m.bytes) }
                }
                self.publishQueued()
            }
        }
    }

    /// Stop queued downloads of these tracks. A file that lands afterward is dropped.
    func stopAll(_ tracks: [AudioTrack]) {
        let ids = Set(tracks.map(\.track))
        for (task, info) in bulkTasks where ids.contains(info.track) {
            bulkDone.insert(task)
            bulkTasks[task] = nil
        }
        ids.forEach { starting[$0] = nil }
        publishQueued()
        background.getAllTasks { [weak self] tasks in
            let stop = tasks.filter { BackgroundDownloads.parse($0.taskDescription).map { ids.contains($0.track) } ?? false }
            stop.forEach { $0.cancel() }
            let stopped = Set(stop.map(\.taskIdentifier))
            DispatchQueue.main.async { self?.bulkDone.formUnion(stopped) }
        }
    }

    /// Stop and delete these tracks' files.
    func removeAll(_ tracks: [AudioTrack]) {
        stopAll(tracks)
        tracks.forEach {
            try? FileManager.default.removeItem(at: path(for: $0))
            localKnown[$0.track] = false
        }
        changes += 1
    }

    /// At launch: remove saved recordings this build no longer lists, and stop background downloads of
    /// them. Files are kept by their path on the server, so an update that moves a recording (a re-encode,
    /// a replaced recording, a voice dropped) would otherwise leave the old file on the phone for good; a
    /// downloaded book is gigabytes (phone test round 5). `listed` is every file the build can play.
    func removeUnlisted(keeping listed: Set<String>) {
        let root = root
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let removed = PlaybackLogic.unlistedFiles(in: root, listed: listed)
                .filter { (try? FileManager.default.removeItem(at: $0)) != nil }.count
            DispatchQueue.main.async {
                if removed > 0 { self?.changes += 1 }
            }
        }
        // As stopAll does: a stopped task's late report is dropped, and it's no longer counted as queued
        // (navigation re-review, finding 2).
        background.getAllTasks { [weak self] tasks in
            let stop = tasks.filter { BackgroundDownloads.parse($0.taskDescription).map { !listed.contains($0.file) } ?? false }
            stop.forEach { $0.cancel() }
            let stopped = Set(stop.map(\.taskIdentifier))
            guard !stopped.isEmpty else { return }
            DispatchQueue.main.async {
                guard let self else { return }
                self.bulkDone.formUnion(stopped)
                stopped.forEach { self.bulkTasks[$0] = nil }
                self.publishQueued()
            }
        }
    }

    /// Space the phone can give to downloads the listener asked for.
    static var freeBytes: Int64 {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        return (try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? 0
    }

    /// A background download finished: put the file in place when it's whole and still wanted. Runs on
    /// the main queue, before the system deletes the temporary file.
    fileprivate func landed(task: Int, track: Int, bytes: Int, file: String, at location: URL, status: Int?) {
        guard !bulkDone.contains(task) else { return }        // stopped or removed since
        bulkDone.insert(task)
        bulkTasks[task] = nil
        publishQueued()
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
            // Checked again on disk next time: a task from an older build can carry the same track at an old
            // path (navigation re-review, finding 2).
            localKnown[track] = nil
            changes += 1
        } catch {}
    }

    fileprivate func ended(task: Int) {
        bulkDone.insert(task)
        if bulkTasks.removeValue(forKey: task) != nil { publishQueued() }
    }

    func remove(_ track: AudioTrack) {
        try? FileManager.default.removeItem(at: path(for: track))
        localKnown[track.track] = false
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
    /// The session reported its events before iOS handed over the completion: call it when it comes
    /// (downloads review, finding 6).
    static var eventsFinishedEarly = false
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
        store?.landed(task: downloadTask.taskIdentifier, track: d.track, bytes: d.bytes, file: d.file, at: location,
                      status: (downloadTask.response as? HTTPURLResponse)?.statusCode)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        store?.ended(task: task.taskIdentifier)
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        if let finish = Self.finishEvents {
            finish()
            Self.finishEvents = nil
        } else {
            Self.eventsFinishedEarly = true
        }
    }
}
