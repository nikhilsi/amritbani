import Foundation

/// Recordings kept on the phone (spec 4.3). The first Play streams from R2 and downloads the track while
/// it plays; starting a set downloads the whole set. Files live in Application Support/Audio, marked to
/// skip iCloud backup, so iOS doesn't purge them the way it can purge Caches. A file counts only when
/// its size matches the catalog's, so a download cut short is never played.
@Observable
final class DownloadStore {
    /// Tracks being downloaded now.
    private(set) var downloading: Set<Int> = []
    /// Bumped when a download lands or a file is removed, so screens that show storage refresh.
    private(set) var changes = 0

    private let root: URL

    init() {
        root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Audio", isDirectory: true)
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

    /// Download a track unless it's already on the phone or on its way.
    func download(_ track: AudioTrack, baseURL: String) {
        guard localURL(for: track) == nil, !downloading.contains(track.track), let url = track.url(base: baseURL) else { return }
        downloading.insert(track.track)
        let destination = path(for: track)
        let expected = track.bytes
        let id = track.track
        URLSession.shared.downloadTask(with: url) { [weak self] temporary, response, error in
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
            Task { @MainActor in
                self?.downloading.remove(id)
                if landed { self?.changes += 1 }
            }
        }.resume()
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
