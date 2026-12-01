import AVFoundation
import Foundation

/// Family voices (#667, docs/family-voice-spec.md): a family member's own recordings of banis, kept on the
/// phone in Application Support/Voices with the timing the phone worked out for each. They're in iCloud
/// backup, unlike downloads, since they can't be downloaded again (F4). Each recording is one more track in
/// the list the voice choice, sets and Continue read (F7); its number and its voice's number start at 900001,
/// after every catalog number, so a family voice never becomes another bani's default.
@MainActor
@Observable
final class FamilyVoiceStore {
    struct Recording: Codable, Identifiable, Equatable {
        let track: Int
        let voiceId: Int
        let name: String
        let bani: Int
        let file: String
        let duration: Double
        let bytes: Int
        /// Lines that light, and the lines at the length shown when it was timed, for the summary.
        let lit: Int
        let total: Int
        let added: Date
        var id: Int { track }
    }

    nonisolated static let firstNumber = 900_001
    /// Family voices are offered at every length (F2): the aligner skips lines that weren't said.
    static let allLengths = TraditionLength.allCases.map(\.rawValue)

    nonisolated static func isFamily(_ track: Int) -> Bool { track >= firstNumber }

    private(set) var recordings: [Recording] = []
    @ObservationIgnored private let root: URL
    private var indexURL: URL { root.appendingPathComponent("voices.json") }

    init() {
        root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Voices", isDirectory: true)
        if let data = try? Data(contentsOf: indexURL),
           let saved = try? JSONDecoder().decode([Recording].self, from: data) {
            // A recording whose file has gone (an interrupted save) isn't listed.
            recordings = saved.filter { FileManager.default.fileExists(atPath: root.appendingPathComponent($0.file).path) }
        }
    }

    /// The recordings as tracks, for the one track list (DataService.tracks).
    var tracks: [AudioTrack] {
        recordings.map { r in
            AudioTrack(track: r.track, bani: r.bani, voice: r.name, voiceId: r.voiceId, lengths: Self.allLengths, file: r.file,
                       duration: r.duration, bytes: r.bytes, source: "family",
                       passRate: Double(r.lit) / Double(max(1, r.total)), timed: true)
        }
    }

    /// Each family voice once, in the order added.
    var voices: [(id: Int, name: String)] {
        var seen = Set<Int>()
        return recordings.sorted { $0.added < $1.added }.compactMap { r in
            seen.insert(r.voiceId).inserted ? (r.voiceId, r.name) : nil
        }
    }

    func recording(track: Int) -> Recording? { recordings.first { $0.track == track } }

    func recording(voiceId: Int, bani: Int) -> Recording? { recordings.first { $0.voiceId == voiceId && $0.bani == bani } }

    func fileURL(track: Int) -> URL? {
        recording(track: track).map { root.appendingPathComponent($0.file) }
    }

    func timing(track: Int) -> [TimingEntry] {
        guard let r = recording(track: track),
              let data = try? Data(contentsOf: root.appendingPathComponent("\(r.track).json")),
              let timing = try? JSONDecoder().decode(TrackTiming.self, from: data) else { return [] }
        return timing.entries
    }

    /// The voice number for a name: the existing family voice with that name, else a new number.
    func voiceId(forName name: String) -> Int {
        if let v = voices.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) { return v.id }
        return max(Self.firstNumber - 1, recordings.map(\.voiceId).max() ?? 0) + 1
    }

    /// Saves a timed recording: the audio moved into Voices, its timing beside it, then the index. A recording
    /// by the same voice of the same bani is replaced (F3; the screen asks first).
    @discardableResult
    func save(audio: URL, name: String, bani: Int, timing: FamilyVoiceTimer.Result, lit: Int, total: Int) throws -> Recording {
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let voiceId = voiceId(forName: name)
        let track = max(Self.firstNumber - 1, recordings.map(\.track).max() ?? 0) + 1
        let file = "\(track).m4a"
        let target = root.appendingPathComponent(file)
        try fm.moveItem(at: audio, to: target)
        let timingFile: [String: Any] = ["track": track, "bani": bani, "lines": timing.rows]
        try JSONSerialization.data(withJSONObject: timingFile).write(to: root.appendingPathComponent("\(track).json"), options: .atomic)
        let bytes = (try? fm.attributesOfItem(atPath: target.path)[.size] as? Int) ?? 0
        let recording = Recording(track: track, voiceId: voiceId, name: name, bani: bani, file: file, duration: timing.duration,
                                  bytes: bytes, lit: lit, total: total, added: Date())
        let replaced = recordings.filter { $0.voiceId == voiceId && $0.bani == bani }
        recordings.removeAll { $0.voiceId == voiceId && $0.bani == bani }
        recordings.append(recording)
        try writeIndex()
        replaced.forEach(deleteFiles)
        return recording
    }

    func remove(track: Int) {
        guard let r = recording(track: track) else { return }
        recordings.removeAll { $0.track == track }
        try? writeIndex()
        deleteFiles(r)
    }

    private func deleteFiles(_ r: Recording) {
        try? FileManager.default.removeItem(at: root.appendingPathComponent(r.file))
        try? FileManager.default.removeItem(at: root.appendingPathComponent("\(r.track).json"))
    }

    private func writeIndex() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(recordings).write(to: indexURL, options: .atomic)
    }

    // MARK: Bringing a recording in

    /// A chosen recording, copied into a temporary file as AAC, mono, 64 kbps (F4), in whatever format iOS's
    /// own audio engine opens (F5). Throws when it can't be opened.
    nonisolated static func importAudio(from source: URL) throws -> URL {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let input = try AVAudioFile(forReading: source)
        let target = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        let output = try AVAudioFile(forWriting: target, settings: recordingSettings, commonFormat: .pcmFormatFloat32, interleaved: false)
        guard let converter = AVAudioConverter(from: input.processingFormat, to: output.processingFormat) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let chunk: AVAudioFrameCount = 1 << 16
        var ended = false
        while !ended {
            guard let inBuffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: chunk) else { throw CocoaError(.fileReadCorruptFile) }
            // Reading past the end throws (end of file, -39) rather than returning nothing, so stop at the length.
            let left = input.length - input.framePosition
            if left > 0 { try input.read(into: inBuffer, frameCount: AVAudioFrameCount(min(Int64(chunk), left))) }
            if inBuffer.frameLength == 0 { ended = true }
            let capacity = AVAudioFrameCount(Double(inBuffer.frameLength) * output.processingFormat.sampleRate / input.processingFormat.sampleRate) + 4096
            guard let outBuffer = AVAudioPCMBuffer(pcmFormat: output.processingFormat, frameCapacity: capacity) else { throw CocoaError(.fileReadCorruptFile) }
            var given = false
            var error: NSError?
            _ = converter.convert(to: outBuffer, error: &error) { _, status in
                if ended {
                    status.pointee = .endOfStream
                    return nil
                }
                if given {
                    status.pointee = .noDataNow
                    return nil
                }
                given = true
                status.pointee = .haveData
                return inBuffer
            }
            if let error { throw error }
            if outBuffer.frameLength > 0 { try output.write(from: outBuffer) }
        }
        guard input.length > 0 else { throw CocoaError(.fileReadCorruptFile) }
        return target
    }

    /// AAC, mono, 64 kbps: about 30 MB an hour (F4). The recorder uses the same.
    nonisolated static var recordingSettings: [String: Any] {
        [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 64_000]
    }
}
