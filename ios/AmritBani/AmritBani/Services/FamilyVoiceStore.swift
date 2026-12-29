import AVFoundation
import Foundation

/// Family voices (#667, docs/family-voice-spec.md): a family member's own recordings of banis, kept on the
/// phone in Application Support/Voices with the timing the phone worked out for each. They're in iCloud
/// backup, unlike downloads, since they can't be downloaded again (F4). Each recording is one more track in
/// the list the voice choice, sets and Continue read (F7); its number and its voice's number start at 900001,
/// after every catalog number, so a family voice never becomes another bani's default.
///
/// A recording is saved the moment it's finished or chosen, before its timing, so nothing can lose it: until
/// it's timed it plays as a voice without the lit line, and the timing is tried again at the next launch
/// (review finding 2). Numbers are never reused, so a saved place or voice choice can't point at someone else
/// (review finding 5).
@MainActor
@Observable
final class FamilyVoiceStore {
    struct Recording: Codable, Identifiable, Equatable {
        let track: Int
        let voiceId: Int
        let name: String
        let bani: Int
        let file: String
        var duration: Double
        let bytes: Int
        /// Lines that light, and the lines at the length shown when it was timed, for the summary.
        var lit: Int
        var total: Int
        let added: Date
        /// True until its timing is done.
        var pending: Bool?
        var id: Int { track }
        var isPending: Bool { pending == true }
        /// Plays with the lit line: timed, and at least one line lit (review finding 9).
        var isTimed: Bool { !isPending && lit > 0 }
    }

    private struct Index: Codable {
        var nextTrack: Int
        var nextVoice: Int
        var recordings: [Recording]
    }

    nonisolated static let firstNumber = 900_001
    /// Family voices are offered at every length (F2): the timing skips lines that weren't said.
    static let allLengths = TraditionLength.allCases.map(\.rawValue)

    nonisolated static func isFamily(_ track: Int) -> Bool { track >= firstNumber }

    private(set) var recordings: [Recording] = []
    @ObservationIgnored private var nextTrack = firstNumber
    @ObservationIgnored private var nextVoice = firstNumber
    /// Recordings being timed now, so the sheet and the launch retry never time one twice.
    @ObservationIgnored private var timing: Set<Int> = []
    @ObservationIgnored private let root: URL
    private var indexURL: URL { root.appendingPathComponent("voices.json") }

    init() {
        root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Voices", isDirectory: true)
        guard let data = try? Data(contentsOf: indexURL) else { return }
        if let index = try? JSONDecoder().decode(Index.self, from: data) {
            recordings = index.recordings
            nextTrack = index.nextTrack
            nextVoice = index.nextVoice
        } else if let old = try? JSONDecoder().decode([Recording].self, from: data) {     // the first build's list
            recordings = old
            nextTrack = (old.map(\.track).max() ?? Self.firstNumber - 1) + 1
            nextVoice = (old.map(\.voiceId).max() ?? Self.firstNumber - 1) + 1
        }
        // A recording whose file has gone isn't listed.
        recordings = recordings.filter { FileManager.default.fileExists(atPath: root.appendingPathComponent($0.file).path) }
    }

    /// The recordings as tracks, for the one track list (DataService.tracks).
    var tracks: [AudioTrack] {
        recordings.map { r in
            AudioTrack(track: r.track, bani: r.bani, voice: r.name, voiceId: r.voiceId, lengths: Self.allLengths, file: r.file,
                       duration: r.duration, bytes: r.bytes, source: "family",
                       passRate: Double(r.lit) / Double(max(1, r.total)), timed: r.isTimed)
        }
    }

    /// Each family voice once, in the order added.
    var voices: [(id: Int, name: String)] {
        var seen = Set<Int>()
        return recordings.sorted { $0.added < $1.added }.compactMap { r in
            seen.insert(r.voiceId).inserted ? (r.voiceId, r.name) : nil
        }
    }

    var pendingRecordings: [Recording] { recordings.filter(\.isPending) }

    func recording(track: Int) -> Recording? { recordings.first { $0.track == track } }

    func recording(voiceId: Int, bani: Int) -> Recording? { recordings.first { $0.voiceId == voiceId && $0.bani == bani } }

    func fileURL(track: Int) -> URL? {
        recording(track: track).map { root.appendingPathComponent($0.file) }
    }

    func timing(track: Int) -> [TimingEntry] {
        guard let r = recording(track: track), r.isTimed,
              let data = try? Data(contentsOf: root.appendingPathComponent("\(r.track).json")),
              let timing = try? JSONDecoder().decode(TrackTiming.self, from: data) else { return [] }
        return timing.entries
    }

    /// The family voice with this name (any capitals), so "mataji" joins Mataji (review finding 11).
    func existingVoice(named name: String) -> (id: Int, name: String)? {
        voices.first { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    /// The voice number for a name: the existing family voice with that name, else the next new number.
    func voiceId(forName name: String) -> Int { existingVoice(named: name)?.id ?? nextVoice }

    /// Saves a finished or chosen recording before its timing, under a file name that reads well when shared
    /// ("Mataji, Japji Sahib.m4a" with its number). A recording by the same voice of the same bani is replaced
    /// (F3; the screen asks first). The index is written before anything is deleted.
    @discardableResult
    func addPending(audio: URL, name typed: String, bani: Int, baniTitle: String) throws -> Recording {
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let existing = existingVoice(named: typed)
        let name = existing?.name ?? typed
        let voiceId = existing?.id ?? nextVoice
        let track = nextTrack
        let file = "\(Self.safe(name)), \(Self.safe(baniTitle)) \(track).m4a"
        let target = root.appendingPathComponent(file)
        if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }     // a stray from an interrupted save
        try fm.moveItem(at: audio, to: target)
        let duration = (try? AVAudioFile(forReading: target)).map { Double($0.length) / $0.processingFormat.sampleRate } ?? 0
        let bytes = (try? fm.attributesOfItem(atPath: target.path)[.size] as? Int) ?? 0
        let recording = Recording(track: track, voiceId: voiceId, name: name, bani: bani, file: file, duration: duration,
                                  bytes: bytes, lit: 0, total: 0, added: Date(), pending: true)
        let replaced = recordings.filter { $0.voiceId == voiceId && $0.bani == bani }
        let list = recordings.filter { !($0.voiceId == voiceId && $0.bani == bani) } + [recording]
        try writeIndex(Index(nextTrack: track + 1, nextVoice: existing == nil ? voiceId + 1 : nextVoice, recordings: list))
        recordings = list
        nextTrack = track + 1
        if existing == nil { nextVoice = voiceId + 1 }
        replaced.forEach(deleteFiles)
        return recording
    }

    /// Times a saved recording on the phone and keeps the result. `shownRows` are the bani's rows at the length
    /// on screen, for the summary's count; without them the count is over every row. Throws CancellationError
    /// when the task is cancelled; the recording stays, to be timed again.
    func time(track: Int, data: DataService, model: KirtanModelStore, shownRows: Set<Int>? = nil,
              progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws -> Recording {
        guard let r = recording(track: track), let audio = fileURL(track: track), model.state == .ready,
              !timing.contains(track) else { throw CocoaError(.fileReadUnknown) }
        guard let lines = await data.timingLines(baniId: r.bani) else { throw CocoaError(.fileReadCorruptFile) }
        timing.insert(track)
        defer { timing.remove(track) }
        let (compiled, vocab) = (model.compiledModel, model.vocabulary)
        let job = Task.detached(priority: .userInitiated) { () throws -> FamilyVoiceTimer.Result in
            let kirtan = try KirtanModel(compiledModel: compiled, vocabulary: vocab)
            return try FamilyVoiceTimer.time(audio, lines: lines, model: kirtan, progress: progress)
        }
        let result = try await withTaskCancellationHandler { try await job.value } onCancel: { job.cancel() }
        let shown = shownRows ?? Set(lines.map(\.row))
        let lit = result.rows.filter { $0[3] == 0 && shown.contains(Int($0[4])) }.count
        let timingFile: [String: Any] = ["track": track, "bani": r.bani, "lines": result.rows]
        try JSONSerialization.data(withJSONObject: timingFile).write(to: root.appendingPathComponent("\(track).json"), options: .atomic)
        guard let i = recordings.firstIndex(where: { $0.track == track }) else { throw CocoaError(.fileNoSuchFile) }  // removed meanwhile
        var list = recordings
        list[i].duration = result.duration
        list[i].lit = lit
        list[i].total = shown.count
        list[i].pending = nil
        try writeIndex(Index(nextTrack: nextTrack, nextVoice: nextVoice, recordings: list))
        recordings = list
        return list[i]
    }

    /// At launch: time any recording whose timing was cut off (the app was closed, the model wasn't there yet).
    func timePending(data: DataService, model: KirtanModelStore) async {
        guard model.state == .ready, !pendingRecordings.isEmpty else { return }
        await data.ready()              // the lines come from the line index, which loads at the same time
        for r in pendingRecordings { _ = try? await time(track: r.track, data: data, model: model) }
    }

    func remove(track: Int) {
        guard let r = recording(track: track) else { return }
        let list = recordings.filter { $0.track != track }
        try? writeIndex(Index(nextTrack: nextTrack, nextVoice: nextVoice, recordings: list))
        recordings = list
        deleteFiles(r)
    }

    private func deleteFiles(_ r: Recording) {
        try? FileManager.default.removeItem(at: root.appendingPathComponent(r.file))
        try? FileManager.default.removeItem(at: root.appendingPathComponent("\(r.track).json"))
    }

    private func writeIndex(_ index: Index) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(index).write(to: indexURL, options: .atomic)
    }

    /// A name made safe for a file name: no slashes or colons.
    private static func safe(_ s: String) -> String {
        String(s.map { "/:\\".contains($0) ? "-" : $0 }).trimmingCharacters(in: .whitespacesAndNewlines)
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
        converter.downmix = true                              // stereo to mono with both channels (review finding 12)
        var finished = false
        defer { if !finished { try? FileManager.default.removeItem(at: target) } }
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
        finished = true
        return target
    }

    /// AAC, mono, 64 kbps: about 30 MB an hour (F4). The recorder uses the same.
    nonisolated static var recordingSettings: [String: Any] {
        [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 64_000]
    }
}
