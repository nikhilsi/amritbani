#if DEBUG
import Foundation

/// Test aid for phone rounds: appends one JSON line to a file in Application Support, to pull with devicectl
/// afterwards. Debug builds only; nothing like it is in a TestFlight or App Store build.
enum DebugLog {
    static func append(_ file: String, _ entry: [String: Any]) {
        var record = entry
        record["at"] = Date().timeIntervalSince1970
        guard let data = try? JSONSerialization.data(withJSONObject: record), let line = String(data: data, encoding: .utf8) else { return }
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(file)
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(Data((line + "\n").utf8))
            try? handle.close()
        } else {
            try? Data((line + "\n").utf8).write(to: url)
        }
    }
}
#endif
