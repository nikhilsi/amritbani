import Foundation
import Network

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
    /// The background tasks running, by task identifier. Keyed by task, not track, so a late report from a
    /// stopped task can't clear a newer one (downloads review, findings 1 and 5). `call` is the downloadAll that
    /// made it, 0 for one found in the session's listing.
    @ObservationIgnored private var bulkTasks: [Int: (track: Int, bytes: Int, call: Int)] = [:]
    /// Tracks whose tasks are being made, shown as queued until they are, with the downloadAll making them.
    @ObservationIgnored private var starting: [Int: (bytes: Int, call: Int)] = [:]
    /// Counts the downloadAll calls: a task made by a call that was stopped meanwhile is cancelled (ShirdiVani's
    /// download review, finding 4).
    @ObservationIgnored private var calls = 0
    /// Bytes received so far, by background task. Screens read them through `bytesShown`.
    @ObservationIgnored private var received: [Int: Int] = [:]
    /// Bumped as bytes arrive, at most four times a second, so the Downloads line moves.
    private(set) var progressTick = 0
    @ObservationIgnored private var lastTick = Date.distantPast
    /// What each Downloads row showed last while downloading, so its line never goes back.
    @ObservationIgnored private var shown: [String: Int] = [:]
    /// Tries made so far for a recording whose download came back wrong.
    @ObservationIgnored private var tries: [Int: Int] = [:]
    /// Recordings that didn't download after every try, until they're asked for again. Kept across launches: a whole
    /// book downloads for hours, often with the app closed, and the row says so the next time it's opened.
    private(set) var failed: Set<Int> = Set(UserDefaults.standard.array(forKey: "downloads.failed") as? [Int] ?? []) {
        didSet { if failed != oldValue { UserDefaults.standard.set(failed.sorted(), forKey: "downloads.failed") } }
    }
    /// Recordings asked for in Settings that the play-ahead download was already fetching: left to it, and handed
    /// to the background session if it ends without the file.
    @ObservationIgnored private var handed: [Int: (track: AudioTrack, baseURL: String)] = [:]
    @ObservationIgnored private var watching: Set<Int> = []
    /// Recordings removed in Settings: the bani or set still playing doesn't bring them back. The next thing
    /// played starts fresh.
    @ObservationIgnored private var removedWhilePlaying: Set<Int> = []
    /// On Wi-Fi, or a wired or other connection iOS doesn't count as expensive: whole downloads run only then.
    private(set) var onWiFi = true
    @ObservationIgnored private let monitor = NWPathMonitor()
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
        monitor.pathUpdateHandler = { [weak self] path in
            let wifi = path.status == .satisfied && !path.isExpensive
            DispatchQueue.main.async {
                guard let self, self.onWiFi != wifi else { return }
                self.onWiFi = wifi
            }
        }
        monitor.start(queue: .main)
        refreshQueued()
    }

    /// Rebuild the queued list from the session: only tasks still running or waiting, less any that
    /// ended here. A task that finished while the app was closed is listed as completed before its report
    /// arrives, and must not stay queued (downloads review, finding 1). Tasks made since the listing was asked
    /// for aren't in it, so they're kept.
    func refreshQueued() {
        // A call still making its tasks may have some the listing misses, so its tasks count as made since.
        let asked = DownloadProgress.asked(calls: calls, making: starting.values.map(\.call))
        background.getAllTasks { [weak self] tasks in
            let live = tasks.filter { $0.state == .running || $0.state == .suspended }.compactMap { t in
                BackgroundDownloads.parse(t.taskDescription).map {
                    (id: t.taskIdentifier, track: $0.track, bytes: $0.bytes, received: Int(t.countOfBytesReceived))
                }
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.bulkTasks = DownloadProgress.running(ours: self.bulkTasks, listed: live.map { ($0.id, $0.track, $0.bytes) },
                                                          asked: asked, ended: self.bulkDone, starting: Set(self.starting.keys))
                for t in live where self.bulkTasks[t.id] != nil {
                    self.received[t.id] = max(self.received[t.id] ?? 0, t.received)
                }
                self.publishQueued()
            }
        }
    }

    private func publishQueued() {
        let tracks = Set(bulkTasks.values.map(\.track)).union(starting.keys).union(handed.keys)
        if tracks != queued { queued = tracks }
        queuedBytes = bulkTasks.values.reduce(0) { $0 + $1.bytes } + starting.values.reduce(0) { $0 + $1.bytes }
            + handed.values.reduce(0) { $0 + $1.track.bytes }
        received = received.filter { bulkTasks[$0.key] != nil }
    }

    /// The background session is fetching this track, or about to.
    private func inBackground(_ track: Int) -> Bool {
        starting[track] != nil || bulkTasks.values.contains { $0.track == track }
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
    /// it's still wanted. `playAhead`: asked for by what's playing, not by the listener, so a recording just
    /// removed in Settings stays removed.
    func download(_ tracks: [AudioTrack], baseURL: String, playAhead: Bool = false) {
        if !playAhead { removedWhilePlaying.subtract(tracks.map(\.track)) }
        // Tracks the background session is already fetching are left to it (downloads review, finding 5).
        let bulk = Set(bulkTasks.values.map(\.track)).union(starting.keys)
        let wanted = tracks.filter { localURL(for: $0) == nil && !bulk.contains($0.track) && !removedWhilePlaying.contains($0.track) }
            .compactMap { t in t.url(base: baseURL).map { (track: t, url: $0) } }
        if let active, wanted.first?.track.track != active {
            task?.cancel()          // its completion clears `active` and starts the next one
        }
        waiting = wanted.filter { $0.track.track != active || task?.state == .canceling }
        downloading = Set(waiting.map(\.track.track) + (active.map { [$0] } ?? []))
        startNext()
    }

    /// The share of a track downloaded so far, while it's downloading, on its own or in the background session.
    func progress(for track: AudioTrack) -> Double? {
        if active == track.track, let task { return task.progress.fractionCompleted }
        guard let id = bulkTasks.first(where: { $0.value.track == track.track })?.key, track.bytes > 0 else { return nil }
        return min(1, Double(received[id] ?? 0) / Double(track.bytes))
    }

    /// Something new is playing: what was removed before it may be kept again.
    func allowPlayAhead() { removedWhilePlaying = [] }

    private func startNext() {
        guard active == nil else { return }
        // One that landed meanwhile, or that the background session took over, isn't fetched twice.
        waiting.removeAll { localURL(for: $0.track) != nil || inBackground($0.track.track) }
        downloading = Set(waiting.map(\.track.track))
        guard !waiting.isEmpty else { return }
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
                let left = self.handed.removeValue(forKey: track.track)
                if done, self.removedWhilePlaying.contains(track.track) {
                    self.remove(track)          // removed in Settings as it landed
                } else if done {
                    self.localKnown[track.track] = true
                    self.changes += 1
                } else if let left {
                    self.downloadAll([left.track], baseURL: left.baseURL)
                }
                self.publishQueued()
                self.startNext()
            }
        }
        self.task = task
        task.resume()
    }

    // MARK: Whole downloads (spec 3.6): a voice's banis or a whole book, from Settings

    /// Queue every track not on the phone in the background session, which carries on with the phone
    /// locked. The tasks are made off the main thread: a whole book is 1,430 of them, about 2 seconds
    /// (downloads review, finding 3). They all start at once: iOS wakes the app only when every one is done, so
    /// a few at a time would stop with the phone locked.
    func downloadAll(_ tracks: [AudioTrack], baseURL: String) {
        let ids = Set(tracks.map(\.track))
        failed.subtract(ids)
        removedWhilePlaying.subtract(ids)
        ids.forEach { tries[$0] = nil }
        if let playing = tracks.first(where: { $0.track == active }), localURL(for: playing) == nil {
            handed[playing.track] = (playing, baseURL)
            watchHanded(playing.track)
        }
        let bulk = Set(bulkTasks.values.map(\.track)).union(starting.keys)
        let todo = tracks.filter { localURL(for: $0) == nil && !bulk.contains($0.track) && $0.track != active }
            .compactMap { t in t.url(base: baseURL).map { (url: $0, description: BackgroundDownloads.describe(t), track: t.track, bytes: t.bytes) } }
        guard !todo.isEmpty else {
            publishQueued()
            return
        }
        calls += 1
        let call = calls
        todo.forEach { starting[$0.track] = ($0.bytes, call) }
        publishQueued()
        let session = background!
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let made = todo.map { item -> (task: URLSessionDownloadTask, track: Int, bytes: Int) in
                let task = session.downloadTask(with: item.url)
                task.taskDescription = item.description
                task.resume()
                return (task, item.track, item.bytes)
            }
            DispatchQueue.main.async {
                guard let self else { return }
                for m in made {
                    let id = m.task.taskIdentifier
                    // Stopped while its task was being made, or asked for again by a later call: this one goes.
                    guard self.starting[m.track]?.call == call else {
                        self.bulkDone.insert(id)
                        m.task.cancel()
                        continue
                    }
                    self.starting[m.track] = nil
                    if !self.bulkDone.contains(id) { self.bulkTasks[id] = (m.track, m.bytes, call) }
                }
                self.publishQueued()
            }
        }
    }

    /// The play-ahead download doesn't report as it goes, so the Downloads line looks at it twice a second while a
    /// recording is left to it.
    private func watchHanded(_ track: Int) {
        guard watching.insert(track).inserted else { return }
        Task { [weak self] in
            while self?.handed[track] != nil {
                self?.progressTick += 1
                try? await Task.sleep(for: .milliseconds(500))
            }
            self?.watching.remove(track)
        }
    }

    /// Stop queued downloads of these tracks. A file that lands afterward is dropped, and a task still being made
    /// is cancelled once it is (downloadAll).
    func stopAll(_ tracks: [AudioTrack]) {
        let ids = Set(tracks.map(\.track))
        for (task, info) in bulkTasks where ids.contains(info.track) {
            bulkDone.insert(task)
            bulkTasks[task] = nil
        }
        for id in ids {
            starting[id] = nil
            handed[id] = nil
            tries[id] = nil
        }
        failed.subtract(ids)
        publishQueued()
        background.getAllTasks { [weak self] tasks in
            let found = tasks.compactMap { t in BackgroundDownloads.parse(t.taskDescription).map { (task: t, track: $0.track) } }
                .filter { ids.contains($0.track) }
            DispatchQueue.main.async {
                guard let self else { return }
                let running = Set(self.bulkTasks.keys), starting = Set(self.starting.keys)
                for f in found where DownloadProgress.stops(task: f.task.taskIdentifier, track: f.track, ended: self.bulkDone,
                                                            running: running, starting: starting) {
                    self.bulkDone.insert(f.task.taskIdentifier)
                    f.task.cancel()
                }
            }
        }
    }

    /// Stop and delete these tracks' files, and stop what's playing from bringing them back.
    func removeAll(_ tracks: [AudioTrack]) {
        stopAll(tracks)
        let ids = Set(tracks.map(\.track))
        removedWhilePlaying.formUnion(ids)
        waiting.removeAll { ids.contains($0.track.track) }
        if let active, ids.contains(active) { task?.cancel() }      // its completion clears `active`
        downloading = Set(waiting.map(\.track.track) + (active.map { [$0] } ?? []))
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
    fileprivate func landed(task: Int, track: Int, bytes: Int, file: String, at location: URL, status: Int?, url: URL?) {
        guard !bulkDone.contains(task) else { return }        // stopped or removed since
        bulkDone.insert(task)
        bulkTasks[task] = nil
        defer { publishQueued() }
        let destination = root.appendingPathComponent(file)
        guard status == 200, let size = try? FileManager.default.attributesOfItem(atPath: location.path)[.size] as? Int, size == bytes else {
            tryAgain(track: track, bytes: bytes, file: file, url: url)
            return
        }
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
            tries[track] = nil
            changes += 1
        } catch {
            failed.insert(track)            // no room, most likely: trying again wouldn't help
        }
    }

    /// Bytes arrived for a background task. Screens hear about it at most four times a second.
    fileprivate func receiving(task: Int, bytes: Int) {
        guard !bulkDone.contains(task) else { return }
        received[task] = max(received[task] ?? 0, bytes)
        guard Date().timeIntervalSince(lastTick) >= 0.25 else { return }
        lastTick = Date()
        progressTick += 1
    }

    /// A background task ended. One that failed, rather than being stopped, gets another try. One that iOS cancelled
    /// (`cutOff`: the listener swiped the app away) counts as not downloaded.
    fileprivate func ended(task: Int, failed error: Bool, cutOff: Bool, track: Int?, bytes: Int, file: String, url: URL?) {
        let stopped = bulkDone.contains(task)
        bulkDone.insert(task)
        bulkTasks[task] = nil
        if cutOff, !stopped, let track { failed.insert(track) }
        if error, !stopped, let track { tryAgain(track: track, bytes: bytes, file: file, url: url) }
        publishQueued()
    }

    /// The download came back wrong: ask once more after a moment, up to DownloadProgress.maxTries in all.
    private func tryAgain(track: Int, bytes: Int, file: String, url: URL?) {
        guard let next = DownloadProgress.nextTry(after: tries[track]), let url else {
            tries[track] = nil
            failed.insert(track)
            return
        }
        tries[track] = next
        let task = background.downloadTask(with: url)
        task.taskDescription = "\(track) \(bytes) \(file)"
        task.earliestBeginDate = Date().addingTimeInterval(DownloadProgress.delay(beforeTry: next))
        calls += 1
        bulkTasks[task.taskIdentifier] = (track, bytes, calls)
        task.resume()
    }

    func remove(_ track: AudioTrack) {
        try? FileManager.default.removeItem(at: path(for: track))
        localKnown[track.track] = false
        changes += 1
    }

    /// What a Downloads row shows while its tracks download: what's on the phone and what has arrived so far
    /// (DownloadProgress.bytes). `row` keeps its last figure, so the line never goes back.
    func bytesShown(_ tracks: [AudioTrack], row: String) -> Int {
        var arriving: [Int: Int] = [:]
        for (id, info) in bulkTasks { arriving[info.track] = max(arriving[info.track] ?? 0, received[id] ?? 0) }
        if let active, handed[active] != nil, let task { arriving[active] = Int(task.countOfBytesReceived) }
        let stored = Set(tracks.filter { localURL(for: $0) != nil }.map(\.track))
        let bytes = DownloadProgress.bytes(of: tracks.map { ($0.track, $0.bytes) }, stored: stored, received: arriving, shown: shown[row] ?? 0)
        shown[row] = bytes
        return bytes
    }

    /// The row isn't downloading: its next download starts counting afresh.
    func forgetShown(row: String) { shown[row] = nil }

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
                      status: (downloadTask.response as? HTTPURLResponse)?.statusCode, url: downloadTask.originalRequest?.url)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        store?.receiving(task: downloadTask.taskIdentifier, bytes: Int(totalBytesWritten))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let d = Self.parse(task.taskDescription)
        let failed = error.map { ($0 as? URLError)?.code != .cancelled } ?? false
        let cutOff = (error as NSError?)?.userInfo[NSURLErrorBackgroundTaskCancelledReasonKey] != nil
        store?.ended(task: task.taskIdentifier, failed: failed, cutOff: cutOff, track: d?.track, bytes: d?.bytes ?? 0, file: d?.file ?? "",
                     url: task.originalRequest?.url)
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
