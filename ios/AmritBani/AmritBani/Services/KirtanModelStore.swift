import CoreML
import CryptoKit
import Foundation
import Network
import UIKit

/// Find by listening's kirtan model on the phone (#689, docs/listen-spec.md): downloaded once from our R2
/// (audio.amritbani.app/models/<version>/, put there by scripts/upload_kirtan_model.py), checked file by file
/// against the SHA-256 the app holds, compiled by Core ML, and kept in Application Support/Models. That's apart
/// from the Audio folder, so the launch clean-up of old recordings never touches it.
///
/// The files come through a background session, as a whole book's do, so the download keeps going when the
/// phone is locked or the app is left, as the Downloads screen says (review finding 5). Wi-Fi only; it waits
/// for Wi-Fi rather than failing. Nothing here is backed up to iCloud: it can always be downloaded again.
@MainActor
@Observable
final class KirtanModelStore {
    enum State: Equatable {
        case absent
        /// Share of the bytes done, 0 to 1. `waitingForWiFi` while the phone has no Wi-Fi.
        case downloading(Double, waitingForWiFi: Bool)
        case compiling
        case ready
        case failed(String)
    }

    struct File { let path: String; let bytes: Int; let sha256: String }

    /// Version 2: 8-bit weights with 32-bit math. Version 1's 16-bit math gave all zeros on the Simulator's
    /// processor-only Core ML (Dec 1), so Find by listening no longer depends on which chip runs it.
    static let version = "kirtan-v2"
    /// This version's files, copied from the manifest scripts/upload_kirtan_model.py wrote
    /// (data/raw/tools/kirtan-model/manifest.json). Held in the app rather than fetched, so the whole download
    /// is the background session's from the first tap (re-review finding 2), and a changed file on the server
    /// can't pass.
    static let files = [
        File(path: "edge-vocab.json", bytes: 2_658,
             sha256: "1e50a56595c6b2471b02152419d86f1e6275cfbe8ec4241cc6856730a6d00ea9"),
        File(path: "kirtan.mlpackage/Data/com.apple.CoreML/model.mlmodel", bytes: 468_355,
             sha256: "966a3879f962c7b8c42b44a3de19094eab2607fbafc5d6afd30f8ce00e52cecc"),
        File(path: "kirtan.mlpackage/Data/com.apple.CoreML/weights/weight.bin", bytes: 128_505_024,
             sha256: "ebee1bfd4b984030d8064d21885c5b8474220970fe3ee2e3d7936cfcb75fdce3"),
        File(path: "kirtan.mlpackage/Manifest.json", bytes: 617,
             sha256: "188e1c57b26363d359a443ce9d70c96f7a9a53c1ac2454e2e09b7c25821aec9e"),
    ]
    static let downloadBytes = files.reduce(0) { $0 + $1.bytes }
    /// The same identifier every launch, so files that arrive while the app is closed report back here
    /// (AppDelegate).
    static let sessionIdentifier = "app.amritbani.model"
    /// Space left free for the phone, as for recordings (spec 3.6).
    static let spare: Int64 = 300_000_000

    private(set) var state: State = .absent

    @ObservationIgnored private let root: URL
    @ObservationIgnored private var session: URLSession!
    @ObservationIgnored private var delegate: ModelDownloads!
    /// A download is under way, so its tasks' reports count.
    @ObservationIgnored private var active = false
    /// Tasks the app stopped itself: their "cancelled" reports aren't failures (re-review finding 4).
    @ObservationIgnored private var stopped: Set<Int> = []
    /// Bytes written so far by each file still downloading, by task.
    @ObservationIgnored private var written: [Int: Int64] = [:]
    /// Bytes of the files already in the staging folder.
    @ObservationIgnored private var stagedBytes = 0
    @ObservationIgnored private var monitor: NWPathMonitor?
    @ObservationIgnored private var onWiFi = true
    /// Bumped whenever a download is stopped or cleared, so a compile begun before comes to nothing.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var finishing = false

    var compiledModel: URL { root.appendingPathComponent("\(Self.version).mlmodelc", isDirectory: true) }
    var vocabulary: URL { root.appendingPathComponent("\(Self.version)-vocab.json") }
    /// Where the files gather while they download.
    private var staging: URL { root.appendingPathComponent("\(Self.version)-download", isDirectory: true) }

    init() {
        root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Models", isDirectory: true)
        let config = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        config.allowsExpensiveNetworkAccess = false      // 128 MB: Wi-Fi only, like a whole book
        config.allowsConstrainedNetworkAccess = false
        config.isDiscretionary = false                   // the listener asked for it now
        config.sessionSendsLaunchEvents = true
        delegate = ModelDownloads(store: self)
        session = URLSession(configuration: config, delegate: delegate, delegateQueue: .main)
        clearOldFiles()
        let fm = FileManager.default
        let hasModel = fm.fileExists(atPath: compiledModel.path), hasVocab = fm.fileExists(atPath: vocabulary.path)
        if hasModel, hasVocab {
            try? fm.removeItem(at: staging)
            state = .ready
        } else {
            if hasModel || hasVocab {                             // half an install: neither half is used
                try? fm.removeItem(at: compiledModel)
                try? fm.removeItem(at: vocabulary)
            }
            resumeAfterLaunch()
        }
    }

    /// The message for the Not enough space alert when the phone can't take the model and still keep 300 MB
    /// free; nil when there's room. The compile's temporary copy fits in that 300 MB.
    static var shortOfSpace: String? {
        let room = DownloadStore.freeBytes - spare
        guard room < Int64(downloadBytes) else { return nil }
        let size = { (bytes: Int64) in ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
        return String(localized: "Find by listening needs \(size(Int64(downloadBytes) / 1_000_000 * 1_000_000)). There's room for \(size(max(0, room))), leaving 300 MB free for the \(UIDevice.current.model).")
    }

    /// Starts the download, or does nothing when it's running or done. Files already in the staging folder
    /// from an earlier try aren't fetched again.
    func download(baseURL: String) {
        switch state {
        case .downloading, .compiling, .ready: return
        default: break
        }
        generation += 1
        let gen = generation
        active = true
        state = .downloading(share, waitingForWiFi: false)
        watchNetwork()
        let base = baseURL + "models/\(Self.version)/"
        // Whatever is left from before (a failed try) is stopped, then every missing file is queued fresh, in one
        // step on the main queue, so the listing can't catch the new tasks (re-review finding 4).
        session.getAllTasks { tasks in
            DispatchQueue.main.async { [weak self] in
                guard let self, gen == self.generation else { return }
                self.stop(tasks)
                do { try self.queueMissing(base: base) } catch { self.fail(error) }
            }
        }
    }

    /// Stops the download and clears what came so far.
    func cancel() {
        clear()
        if state != .ready { state = .absent }
    }

    func remove() {
        cancel()
        try? FileManager.default.removeItem(at: compiledModel)
        try? FileManager.default.removeItem(at: vocabulary)
        state = .absent
    }

    // MARK: Downloading

    private func queueMissing(base: String) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var folder = staging
        try? folder.setResourceValues(values)
        stagedBytes = Self.files.filter(isStaged).reduce(0) { $0 + $1.bytes }
        for file in Self.files where !isStaged(file) {
            guard let url = URL(string: base + file.path) else { throw URLError(.badURL) }
            let task = session.downloadTask(with: url)
            task.taskDescription = Self.version + "/" + file.path       // the version too (re-review finding 6)
            task.countOfBytesClientExpectsToReceive = Int64(file.bytes)
            task.resume()
        }
        publishProgress()
        finishIfComplete()
    }

    private func stop(_ tasks: [URLSessionTask]) {
        for task in tasks {
            stopped.insert(task.taskIdentifier)
            task.cancel()
        }
    }

    /// Stops every task and removes the staging folder: after Stop, and after a failure, so nothing is left
    /// half-done on the phone (re-review finding 7).
    private func clear() {
        generation += 1
        active = false
        finishing = false
        session.getAllTasks { tasks in
            DispatchQueue.main.async { [weak self] in self?.stop(tasks) }
        }
        written = [:]
        stagedBytes = 0
        stopWatchingNetwork()
        try? FileManager.default.removeItem(at: staging)
    }

    private func fail(_ error: Error) {
        clear()
        state = .failed(error.localizedDescription)
    }

    private func file(for task: URLSessionTask) -> File? {
        let prefix = Self.version + "/"
        guard let description = task.taskDescription, description.hasPrefix(prefix) else { return nil }
        let path = String(description.dropFirst(prefix.count))
        return Self.files.first { $0.path == path }
    }

    private func isStaged(_ file: File) -> Bool {
        let size = try? FileManager.default.attributesOfItem(atPath: staging.appendingPathComponent(file.path).path)[.size] as? Int
        return size == file.bytes
    }

    private var share: Double {
        min(1, Double(stagedBytes + Int(written.values.reduce(0, +))) / Double(Self.downloadBytes))
    }

    private func publishProgress() {
        if case .downloading = state { state = .downloading(share, waitingForWiFi: !onWiFi) }
    }

    /// At launch without the model: pick up a download that was running when the app closed, or compile one
    /// that finished meanwhile. A download iOS stopped (the app was force-quit) reports that next, and is
    /// cleared then.
    private func resumeAfterLaunch() {
        guard FileManager.default.fileExists(atPath: staging.path) else { return }
        active = true
        stagedBytes = Self.files.filter(isStaged).reduce(0) { $0 + $1.bytes }
        session.getAllTasks { tasks in
            let live = tasks.contains { $0.state == .running || $0.state == .suspended }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.active, self.state == .absent else { return }
                if live {
                    self.state = .downloading(self.share, waitingForWiFi: false)
                    self.watchNetwork()
                    self.publishProgress()
                } else {
                    self.finishIfComplete()
                }
            }
        }
    }

    /// Removes what other versions left behind, so a new version never leaves 128 MB of the last one on the
    /// phone: their model and download, their tasks still running (re-review finding 6), and compiled copies
    /// left in the temporary folder by a compile that was cut off (re-review finding 5).
    private func clearOldFiles() {
        let fm = FileManager.default
        let keep: Set<String> = [compiledModel.lastPathComponent, vocabulary.lastPathComponent, staging.lastPathComponent]
        for name in (try? fm.contentsOfDirectory(atPath: root.path)) ?? [] where !keep.contains(name) {
            try? fm.removeItem(at: root.appendingPathComponent(name))
        }
        let tmp = fm.temporaryDirectory
        for name in (try? fm.contentsOfDirectory(atPath: tmp.path)) ?? [] where name.hasSuffix(".mlmodelc") {
            try? fm.removeItem(at: tmp.appendingPathComponent(name))
        }
        let prefix = Self.version + "/"
        session.getAllTasks { tasks in
            tasks.filter { !($0.taskDescription ?? "").hasPrefix(prefix) }.forEach { $0.cancel() }
        }
    }

    // MARK: Wi-Fi

    /// Watches for Wi-Fi while downloading, to say "Waiting for Wi-Fi" when there's none. A background session
    /// waits for Wi-Fi without saying so.
    private func watchNetwork() {
        guard monitor == nil else { return }
        let m = NWPathMonitor()
        m.pathUpdateHandler = { [weak self] path in
            let wifi = path.status == .satisfied && !path.isExpensive && !path.isConstrained
            MainActor.assumeIsolated {                            // started on the main queue below
                guard let self else { return }
                self.onWiFi = wifi
                self.publishProgress()
            }
        }
        m.start(queue: .main)
        monitor = m
    }

    private func stopWatchingNetwork() {
        monitor?.cancel()
        monitor = nil
        onWiFi = true
    }

    // MARK: The session's reports (ModelDownloads, on the main queue)

    fileprivate func wrote(_ bytes: Int64, task: URLSessionTask) {
        guard active, !stopped.contains(task.taskIdentifier), file(for: task) != nil else { return }
        written[task.taskIdentifier] = bytes
        publishProgress()
    }

    /// A file arrived: into the staging folder when it's whole. Runs before the system deletes its
    /// temporary copy.
    fileprivate func landed(_ task: URLSessionDownloadTask, at location: URL) {
        written[task.taskIdentifier] = nil
        guard active, !stopped.contains(task.taskIdentifier), let file = file(for: task) else { return }
        let fm = FileManager.default
        let size = try? fm.attributesOfItem(atPath: location.path)[.size] as? Int
        guard (task.response as? HTTPURLResponse)?.statusCode == 200, size == file.bytes else {
            fail(URLError(.badServerResponse))
            return
        }
        let target = staging.appendingPathComponent(file.path)
        do {
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fm.removeItem(at: target)
            try fm.moveItem(at: location, to: target)
            stagedBytes = Self.files.filter(isStaged).reduce(0) { $0 + $1.bytes }
            publishProgress()
        } catch {
            fail(error)
        }
    }

    fileprivate func ended(_ task: URLSessionTask, error: Error?) {
        written[task.taskIdentifier] = nil
        if stopped.remove(task.taskIdentifier) != nil { return }    // the app stopped it
        guard active, file(for: task) != nil else { return }
        if let error {
            // Cancelled by iOS (the app was force-quit, say) clears quietly; anything else is a failure. Either
            // way nothing is left running or half-done (re-review findings 4 and 7).
            if (error as? URLError)?.code == .cancelled {
                cancel()
            } else {
                fail(error)
            }
            return
        }
        finishIfComplete()
    }

    // MARK: Finishing

    private func finishIfComplete() {
        guard active, !finishing, state != .ready, Self.files.allSatisfy(isStaged) else { return }
        finish()
    }

    /// Checks every file against its SHA-256, compiles the model and opens it once, all off the main thread,
    /// and only then puts it in place (review finding 5: a model that won't open is never marked ready).
    private func finish() {
        finishing = true
        stopWatchingNetwork()
        state = .compiling
        let gen = generation
        let checks = Self.files.map { (url: staging.appendingPathComponent($0.path), sha256: $0.sha256) }
        let package = staging.appendingPathComponent("kirtan.mlpackage", isDirectory: true)
        let vocabFile = staging.appendingPathComponent("edge-vocab.json")
        Task { [weak self] in
            let whole = await Task.detached(priority: .userInitiated) {
                checks.allSatisfy { (try? KirtanModelStore.sha256(of: $0.url)) == $0.sha256 }
            }.value
            guard let self, gen == self.generation else { return }
            guard whole else {                                    // a file that doesn't match: start over
                self.fail(URLError(.cannotDecodeContentData))
                return
            }
            do {
                let compiled = try await Task.detached(priority: .userInitiated) { () -> URL in
                    let compiled = try await MLModel.compileModel(at: package)
                    do {
                        _ = try KirtanModel(compiledModel: compiled, vocabulary: vocabFile)
                    } catch {
                        try? FileManager.default.removeItem(at: compiled)
                        throw error
                    }
                    return compiled
                }.value
                guard gen == self.generation else {
                    try? FileManager.default.removeItem(at: compiled)
                    return
                }
                try self.install(compiled: compiled, vocabulary: vocabFile)
                self.finishing = false
                self.active = false
                self.state = .ready
            } catch {
                guard gen == self.generation else { return }
                // The files passed their checksums, so they stay: the next Download compiles them again without
                // fetching them (re-review finding 3: running out of space while compiling, say).
                self.finishing = false
                self.state = .failed(error.localizedDescription)
            }
        }
    }

    private func install(compiled: URL, vocabulary vocabFile: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        try? fm.removeItem(at: compiledModel)
        try? fm.removeItem(at: vocabulary)
        try fm.moveItem(at: compiled, to: compiledModel)
        try fm.moveItem(at: vocabFile, to: vocabulary)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var a = compiledModel, b = vocabulary
        try? a.setResourceValues(values)
        try? b.setResourceValues(values)
        try? fm.removeItem(at: staging)
    }

    /// SHA-256 of a file, read a megabyte at a time.
    nonisolated static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

/// The model's background session delegate. The session calls it on the main queue (hence assumeIsolated),
/// so each file is moved before its temporary copy goes. A task carries its file's path in its description, so a download started
/// before the app closed can still be put in place.
final class ModelDownloads: NSObject, URLSessionDownloadDelegate {
    /// iOS's completion for the session's events when it woke the app for them (AppDelegate).
    static var finishEvents: (() -> Void)?
    /// The session reported its events before iOS handed over the completion: call it when it comes.
    static var eventsFinishedEarly = false
    private weak var store: KirtanModelStore?

    init(store: KirtanModelStore) {
        self.store = store
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        MainActor.assumeIsolated { store?.wrote(totalBytesWritten, task: downloadTask) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        MainActor.assumeIsolated { store?.landed(downloadTask, at: location) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        MainActor.assumeIsolated { store?.ended(task, error: error) }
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
