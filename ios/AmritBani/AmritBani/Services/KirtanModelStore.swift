import CoreML
import CryptoKit
import Foundation

/// Listen's kirtan model on the phone (#689, docs/listen-spec.md): downloaded once from our R2
/// (audio.amritbani.app/models/<version>/, put there by scripts/upload_kirtan_model.py), checked file by file
/// against the SHA-256 in its manifest, compiled by Core ML, and kept in Application Support/Models. That's
/// apart from the Audio folder, so the launch clean-up of old recordings never touches it. Wi-Fi only, like a
/// whole book; it waits for Wi-Fi rather than failing. Not backed up to iCloud: it can always be downloaded
/// again.
@MainActor
@Observable
final class KirtanModelStore {
    enum State: Equatable {
        case absent
        /// Share of the bytes done, 0 to 1. `waitingForWiFi` while the phone is on mobile data.
        case downloading(Double, waitingForWiFi: Bool)
        case compiling
        case ready
        case failed(String)
    }

    struct Manifest: Decodable {
        struct File: Decodable { let path: String; let bytes: Int; let sha256: String }
        let version: String
        let files: [File]
        let bytes: Int
    }

    /// Version 2: 8-bit weights with 32-bit math. Version 1's 16-bit math gave all zeros on the Simulator's
    /// processor-only Core ML (Dec 1), so Listen no longer depends on which chip Core ML picks.
    static let version = "kirtan-v2"
    /// The size shown before downloading, from the manifest of this version (scripts/upload_kirtan_model.py).
    static let downloadBytes = 128_976_654

    private(set) var state: State = .absent
    private var task: Task<Void, Never>?

    private let root: URL
    var compiledModel: URL { root.appendingPathComponent("\(Self.version).mlmodelc", isDirectory: true) }
    var vocabulary: URL { root.appendingPathComponent("\(Self.version)-vocab.json") }

    init() {
        root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Models", isDirectory: true)
        if FileManager.default.fileExists(atPath: compiledModel.path), FileManager.default.fileExists(atPath: vocabulary.path) {
            state = .ready
        }
    }

    /// Bytes the model takes on the phone, for the Downloads screen. Zero when it isn't there.
    var bytesOnPhone: Int {
        guard state == .ready else { return 0 }
        let paths = (FileManager.default.subpaths(atPath: compiledModel.path) ?? []).map { compiledModel.appendingPathComponent($0) }
        return ([vocabulary] + paths).reduce(0) { sum, url in
            sum + ((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
    }

    /// Starts the download, or does nothing when it's running or done.
    func download(baseURL: String) {
        switch state {
        case .downloading, .compiling, .ready: return
        default: break
        }
        state = .downloading(0, waitingForWiFi: false)
        task = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.fetch(base: baseURL + "models/\(Self.version)/")
                self.state = .ready
            } catch {
                // Cancelling ends the session, so a cancelled download can surface as a URL error too.
                self.state = Task.isCancelled || error is CancellationError ? .absent : .failed(error.localizedDescription)
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    func remove() {
        cancel()
        try? FileManager.default.removeItem(at: compiledModel)
        try? FileManager.default.removeItem(at: vocabulary)
        state = .absent
    }

    // MARK: Downloading

    private func fetch(base: String) async throws {
        let config = URLSessionConfiguration.default
        config.allowsExpensiveNetworkAccess = false      // 128 MB: Wi-Fi only, like a whole book
        config.allowsConstrainedNetworkAccess = false
        config.waitsForConnectivity = true
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        // Callbacks on the main queue, as the book downloads do: the delegate belongs to the main actor (the
        // app's default) and moves each file before URLSession deletes its temporary copy.
        let session = URLSession(configuration: config, delegate: nil, delegateQueue: .main)
        defer { session.finishTasksAndInvalidate() }

        guard let manifestURL = URL(string: base + "manifest.json") else { throw URLError(.badURL) }
        let (data, _) = try await session.data(from: manifestURL)
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        guard manifest.version == Self.version else { throw URLError(.cannotParseResponse) }

        let fm = FileManager.default
        let staging = root.appendingPathComponent("\(Self.version)-download", isDirectory: true)
        try? fm.removeItem(at: staging)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }

        var done = 0
        for file in manifest.files {
            try Task.checkCancellation()
            guard let url = URL(string: base + file.path) else { throw URLError(.badURL) }
            let local = staging.appendingPathComponent(file.path)
            try fm.createDirectory(at: local.deletingLastPathComponent(), withIntermediateDirectories: true)
            let before = done
            let tmp = try await download(url, session: session) { [weak self] written, waiting in
                guard let self else { return }
                let share = Double(before + Int(written)) / Double(max(manifest.bytes, 1))
                self.state = .downloading(min(share, 1), waitingForWiFi: waiting)
            }
            let digest = try await Task.detached(priority: .userInitiated) { try Self.sha256(of: tmp) }.value
            guard digest == file.sha256 else { throw URLError(.cannotDecodeContentData) }
            try fm.moveItem(at: tmp, to: local)
            done += file.bytes
        }

        state = .compiling
        let package = staging.appendingPathComponent("kirtan.mlpackage", isDirectory: true)
        let compiled = try await MLModel.compileModel(at: package)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        try? fm.removeItem(at: compiledModel)
        try? fm.removeItem(at: vocabulary)
        try fm.moveItem(at: compiled, to: compiledModel)
        try fm.moveItem(at: staging.appendingPathComponent("edge-vocab.json"), to: vocabulary)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var a = compiledModel, b = vocabulary
        try? a.setResourceValues(values)
        try? b.setResourceValues(values)
        // A quick load, off the main thread, proves the compiled model opens before Listen depends on it.
        let (m, v) = (compiledModel, vocabulary)
        _ = try await Task.detached(priority: .userInitiated) { try KirtanModel(compiledModel: m, vocabulary: v) }.value
    }

    /// Downloads one file to a temporary place, reporting bytes written and whether it's waiting for Wi-Fi.
    private func download(_ url: URL, session: URLSession,
                          progress: @escaping @MainActor (Int64, Bool) -> Void) async throws -> URL {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<URL, Error>) in
                let delegate = DownloadDelegate(progress: progress, done: { result in cont.resume(with: result) })
                let task = session.downloadTask(with: url)
                task.delegate = delegate
                delegate.retain(task)
                task.resume()
            }
        } onCancel: {
            session.invalidateAndCancel()
        }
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

/// One file's download: progress on the main actor, and the finished file moved out of URLSession's temporary
/// place before it's deleted.
private final class DownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let progress: @MainActor (Int64, Bool) -> Void
    private var done: ((Result<URL, Error>) -> Void)?
    private var task: URLSessionTask?

    init(progress: @escaping @MainActor (Int64, Bool) -> Void, done: @escaping (Result<URL, Error>) -> Void) {
        self.progress = progress
        self.done = done
    }

    func retain(_ task: URLSessionTask) { self.task = task }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let p = progress
        MainActor.assumeIsolated { p(totalBytesWritten, false) }    // the session calls back on the main queue
    }

    func urlSession(_ session: URLSession, taskIsWaitingForConnectivity task: URLSessionTask) {
        let p = progress
        MainActor.assumeIsolated { p(0, true) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let keep = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        do {
            if let http = downloadTask.response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            try FileManager.default.moveItem(at: location, to: keep)
            finish(.success(keep))
        } catch {
            finish(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error { finish(.failure(error)) }
    }

    private func finish(_ result: Result<URL, Error>) {
        guard let done else { return }
        self.done = nil
        task = nil
        done(result)
    }
}
