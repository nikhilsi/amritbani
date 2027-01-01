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
///
/// Since #804 (docs/record-shabad-spec.md) a recording can be of a shabad instead of a bani, kirtan included. It
/// isn't a voice for anything: it plays on a screen of its own, and a shabad can have any number of them.
@MainActor
@Observable
final class FamilyVoiceStore {
    struct Recording: Codable, Identifiable, Equatable {
        let track: Int
        var voiceId: Int
        var name: String
        /// 0 for a recording of a shabad.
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
        /// The shabad it's of: its book ("G" or "D"), BaniDB's number, and the line it was recorded from, the one
        /// heard or held, which names it in lists. Nil for a bani's.
        var shabad: Shabad?
        /// It still has the name it was given when it was saved, a date, so it isn't offered as someone's name.
        var unnamed: Bool?
        /// The part of a shabad's recording that lights, 0 to 1.
        var litShare: Double?

        struct Shabad: Codable, Equatable {
            let source: String
            let number: Int
            let line: Int
        }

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
    @ObservationIgnored private var savedUnfinished = false
    /// Recordings being timed now. Asking for one again waits for the same timing, so the sheet, the launch and the
    /// model's arrival never time one twice (#804 review, finding 4).
    @ObservationIgnored private var timings: [Int: Task<Recording, Error>] = [:]
    /// How far each of them has come, 0 to 1.
    private(set) var timingShare: [Int: Double] = [:]
    @ObservationIgnored private let root: URL
    private var indexURL: URL { root.appendingPathComponent("voices.json") }

    init() {
        root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Voices", isDirectory: true)
        load()
    }

    /// The list has been read, or there was none. Until then nothing is written, so a list that can't be read just now
    /// (before the phone's first unlock) isn't replaced by an empty one (#804 review, finding 2).
    @ObservationIgnored private var isLoaded = false

    /// Reads the list, if it hasn't been. Tried again before a recording is saved, and when the app comes back.
    func load() {
        guard !isLoaded else { return }
        let fm = FileManager.default
        guard fm.fileExists(atPath: indexURL.path) else {
            isLoaded = true
            startNumbersAfterFiles()
            return
        }
        guard let data = try? Data(contentsOf: indexURL) else { return }
        if let index = try? JSONDecoder().decode(Index.self, from: data) {
            recordings = index.recordings
            nextTrack = index.nextTrack
            nextVoice = index.nextVoice
        } else if let old = try? JSONDecoder().decode([Recording].self, from: data) {     // the first build's list
            recordings = old
            nextTrack = (old.map(\.track).max() ?? Self.firstNumber - 1) + 1
            nextVoice = (old.map(\.voiceId).max() ?? Self.firstNumber - 1) + 1
        } else {
            // Damaged: kept under another name, and its recordings' files with it.
            try? fm.moveItem(at: indexURL, to: root.appendingPathComponent("voices-damaged-\(Int(Date().timeIntervalSince1970)).json"))
            startNumbersAfterFiles()
        }
        isLoaded = true
        // A recording whose file has gone isn't listed.
        recordings = recordings.filter { fm.fileExists(atPath: root.appendingPathComponent($0.file).path) }
    }

    /// With no list, numbers go on after any file that's there, so a new recording never takes an old one's name.
    private func startNumbersAfterFiles() {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
        let used = names.compactMap { name in
            (name as NSString).deletingPathExtension.split(whereSeparator: { !$0.isNumber }).last.flatMap { Int($0) }
        }.filter { (Self.firstNumber..<Self.firstNumber + 1_000_000).contains($0) }
        if let last = used.max() {
            nextTrack = max(nextTrack, last + 1)
            nextVoice = max(nextVoice, last + 1)
        }
    }

    /// The recordings as tracks, for the one track list (DataService.tracks).
    var tracks: [AudioTrack] {
        recordings.filter { $0.shabad == nil }.map(audioTrack)
    }

    func audioTrack(_ r: Recording) -> AudioTrack {
        AudioTrack(track: r.track, bani: r.bani, voice: r.name, voiceId: r.voiceId, lengths: r.shabad == nil ? Self.allLengths : [],
                   file: r.file, duration: r.duration, bytes: r.bytes, source: "family",
                   passRate: Double(r.lit) / Double(max(1, r.total)), timed: r.isTimed)
    }

    /// A shabad's recordings, the newest first.
    func recordings(source: String, shabad: Int) -> [Recording] {
        recordings.filter { $0.shabad?.number == shabad && $0.shabad?.source == source }.sorted { $0.added > $1.added }
    }

    /// Each family voice once, in the order added.
    var voices: [(id: Int, name: String)] {
        var seen = Set<Int>()
        return recordings.filter { $0.unnamed != true }.sorted { $0.added < $1.added }.compactMap { r in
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
        load()
        let existing = existingVoice(named: typed)
        let name = existing?.name ?? typed
        let voiceId = existing?.id ?? nextVoice
        let recording = try keep(audio, file: "\(Self.safe(name)), \(Self.safe(baniTitle)) \(nextTrack).m4a") { file, duration, bytes in
            Recording(track: nextTrack, voiceId: voiceId, name: name, bani: bani, file: file, duration: duration,
                      bytes: bytes, lit: 0, total: 0, added: Date(), pending: true)
        }
        let replaced = recordings.filter { $0.voiceId == voiceId && $0.bani == bani }
        let list = recordings.filter { !($0.voiceId == voiceId && $0.bani == bani) } + [recording]
        try add(list, newVoice: existing == nil, from: audio, to: recording.file)
        replaced.forEach(deleteFiles)
        return recording
    }

    /// Saves a finished or chosen recording of a shabad (#804) under the name it's given to begin with, before anyone
    /// types one. Nothing is replaced: a shabad can have any number.
    @discardableResult
    func addPending(audio: URL, shabad: Recording.Shabad, name: String) throws -> Recording {
        load()
        let recording = try keep(audio, file: "\(nextTrack).m4a") { file, duration, bytes in
            Recording(track: nextTrack, voiceId: nextVoice, name: name, bani: 0, file: file, duration: duration,
                      bytes: bytes, lit: 0, total: 0, added: Date(), pending: true, shabad: shabad, unnamed: true)
        }
        try add(recordings + [recording], newVoice: true, from: audio, to: recording.file)
        return recording
    }

    /// Moves the audio into Voices and measures it.
    private func keep(_ audio: URL, file: String, _ make: (String, Double, Int) -> Recording) throws -> Recording {
        let fm = FileManager.default
        guard isLoaded else { throw CocoaError(.fileReadUnknown) }
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let target = root.appendingPathComponent(file)
        if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }     // a stray from an interrupted save
        try fm.moveItem(at: audio, to: target)
        let duration = (try? AVAudioFile(forReading: target)).map { Double($0.length) / $0.processingFormat.sampleRate } ?? 0
        let bytes = (try? fm.attributesOfItem(atPath: target.path)[.size] as? Int) ?? 0
        return make(file, duration, bytes)
    }

    /// The list with a new recording in it: the index first, then what's in memory. When the index can't be written (a
    /// full phone), the audio goes back where it came from, so trying again still has it (#804 review, finding 1).
    private func add(_ list: [Recording], newVoice: Bool, from audio: URL, to file: String) throws {
        do {
            try writeIndex(Index(nextTrack: nextTrack + 1, nextVoice: nextVoice + (newVoice ? 1 : 0), recordings: list))
        } catch {
            try? FileManager.default.moveItem(at: root.appendingPathComponent(file), to: audio)
            throw error
        }
        recordings = list
        nextTrack += 1
        if newVoice { nextVoice += 1 }
    }

    /// A recording's new name. The same name as a voice there already makes it that voice, as when it's added, unless
    /// that voice has this bani too: then the two stay apart under one name.
    func rename(track: Int, to typed: String) {
        let name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let i = recordings.firstIndex(where: { $0.track == track }), recordings[i].name != name else { return }
        var list = recordings
        let others = voices.filter { v in recordings.contains { $0.voiceId == v.id && $0.track != track } }
        let same = others.first { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
        let taken = same.map { v in list.contains { $0.track != track && $0.voiceId == v.id && $0.bani == list[i].bani && $0.shabad == nil } } ?? false
        var newVoice = false
        if let same, !taken {
            list[i].voiceId = same.id
            list[i].name = same.name
        } else {
            // A voice of its own when it was sharing one, so the rest keep theirs.
            newVoice = list.contains { $0.track != track && $0.voiceId == list[i].voiceId }
            if newVoice { list[i].voiceId = nextVoice }
            list[i].name = name
        }
        list[i].unnamed = nil
        guard (try? writeIndex(Index(nextTrack: nextTrack, nextVoice: nextVoice + (newVoice ? 1 : 0), recordings: list))) != nil else { return }
        recordings = list
        if newVoice { nextVoice += 1 }
    }

    /// The recording under a file name that reads well when it's shared ("Mataji, Japji Sahib.m4a"): another name for
    /// the same file, so nothing is copied.
    func sharedFile(track: Int, title: String) -> URL? {
        guard let r = recording(track: track), let own = fileURL(track: track) else { return nil }
        let fm = FileManager.default
        let folder = Self.shareFolder(track)
        try? fm.removeItem(at: folder)
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let named = folder.appendingPathComponent("\(Self.safe(r.name)), \(Self.safe(title)).m4a")
        do { try fm.linkItem(at: own, to: named) } catch { return own }
        return named
    }

    /// Times a saved recording on the phone and keeps the result. `shownRows` are the bani's rows at the length on
    /// screen, for the summary's count; without them the count is over every row. It goes on when the screen that asked
    /// closes; cut off by the app closing, it's tried again later.
    @discardableResult
    func time(track: Int, data: DataService, model: KirtanModelStore, shownRows: Set<Int>? = nil) async throws -> Recording {
        if let already = timings[track] { return try await already.value }
        let task = Task { try await self.timeOnce(track: track, data: data, model: model, shownRows: shownRows) }
        timings[track] = task
        timingShare[track] = 0
        defer {
            timings[track] = nil
            timingShare[track] = nil
        }
        return try await task.value
    }

    private func timeOnce(track: Int, data: DataService, model: KirtanModelStore, shownRows: Set<Int>?) async throws -> Recording {
        guard let r = recording(track: track), let audio = fileURL(track: track), model.state == .ready else { throw CocoaError(.fileReadUnknown) }
        await data.ready()              // the lines come from the line index, which loads at launch
        let (compiled, vocab) = (model.compiledModel, model.vocabulary)
        let progress: @Sendable (Double) -> Void = { share in Task { @MainActor in if self.timings[track] != nil { self.timingShare[track] = share } } }
        if let shabad = r.shabad {
            guard let found = data.shabad(containing: shabad.line) else { throw CocoaError(.fileReadCorruptFile) }
            let lines = found.lines.map { (id: $0.id, gurmukhi: $0.g) }
            let result = try await Task.detached(priority: .userInitiated) {
                try FamilyVoiceTimer.timeShabad(audio, lines: lines, model: KirtanModel(compiledModel: compiled, vocabulary: vocab), progress: progress)
            }.value
            let light = result.rows.filter { $0[3] == 0 }
            return try finish(r, result: result, lit: Set(light.map { $0[4] }).count, total: lines.count,
                              share: light.reduce(0) { $0 + $1[2] - $1[1] } / max(1, result.duration))
        }
        guard let lines = await data.timingLines(baniId: r.bani) else { throw CocoaError(.fileReadCorruptFile) }
        let result = try await Task.detached(priority: .userInitiated) {
            try FamilyVoiceTimer.time(audio, lines: lines, model: KirtanModel(compiledModel: compiled, vocabulary: vocab), progress: progress)
        }.value
        let shown = shownRows ?? Set(lines.map(\.row))
        return try finish(r, result: result, lit: result.rows.filter { $0[3] == 0 && shown.contains(Int($0[4])) }.count, total: shown.count)
    }

    /// Keeps a recording's timing. Its name may have changed while it was being timed.
    private func finish(_ r: Recording, result: FamilyVoiceTimer.Result, lit: Int, total: Int, share: Double? = nil) throws -> Recording {
        let track = r.track
        guard recordings.contains(where: { $0.track == track }) else { throw CocoaError(.fileNoSuchFile) }  // removed meanwhile
        let timingFile: [String: Any] = ["track": track, "bani": r.bani, "lines": result.rows]
        try JSONSerialization.data(withJSONObject: timingFile).write(to: root.appendingPathComponent("\(track).json"), options: .atomic)
        guard let i = recordings.firstIndex(where: { $0.track == track }) else { throw CocoaError(.fileNoSuchFile) }
        var list = recordings
        list[i].duration = result.duration
        list[i].lit = lit
        list[i].total = total
        list[i].litShare = share
        list[i].pending = nil
        try writeIndex(Index(nextTrack: nextTrack, nextVoice: nextVoice, recordings: list))
        recordings = list
        return list[i]
    }

    /// Times a recording just saved, whatever screen is open. One that can't be timed now is tried again later.
    func startTiming(track: Int, data: DataService, model: KirtanModelStore) {
        Task { _ = try? await time(track: track, data: data, model: model) }
    }

    /// At launch, and when the model arrives: time any recording whose timing was cut off (the app was closed, the model wasn't there yet).
    func timePending(data: DataService, model: KirtanModelStore) async {
        guard model.state == .ready else { return }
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
        try? FileManager.default.removeItem(at: Self.shareFolder(r.track))
    }

    private static func shareFolder(_ track: Int) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Share-\(track)", isDirectory: true)
    }

    private func writeIndex(_ index: Index) throws {
        guard isLoaded else { throw CocoaError(.fileWriteUnknown) }
        #if DEBUG
        // Test aid: launch with "-ABFailFirstSave" for a phone with no room left, once.
        if !Self.failedOnce, ProcessInfo.processInfo.arguments.contains("-ABFailFirstSave") {
            Self.failedOnce = true
            throw CocoaError(.fileWriteOutOfSpace)
        }
        #endif
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(index).write(to: indexURL, options: .atomic)
    }

    /// A name made safe for a file name: no slashes or colons.
    private static func safe(_ s: String) -> String {
        String(s.map { "/:\\".contains($0) ? "-" : $0 }).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    #if DEBUG
    private static var failedOnce = false

    /// Sample recordings for screenshots and sweeps, with no model needed: a timed one, one with the name it was given,
    /// and a bani's. "-ABSampleRecordings" (FamilyVoiceDebug).
    func addSamples(data: DataService) {
        recordings.forEach { remove(track: $0.track) }
        func silence(_ seconds: Double) -> URL? {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
            guard let file = try? AVAudioFile(forWriting: url, settings: Self.recordingSettings, commonFormat: .pcmFormatFloat32, interleaved: false),
                  let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(seconds * 44_100)) else { return nil }
            buffer.frameLength = buffer.frameCapacity
            return (try? file.write(from: buffer)) == nil ? nil : url
        }
        for (line, name, seconds, share) in [(34821, "Kirtan, Dec 31, 2:14 PM", 65.0, 0.3), (8655, "Bhai Sarabjit Singh", 372.0, 0.9)] {
            guard let audio = silence(seconds), let shabad = data.shabad(containing: line),
                  let r = try? addPending(audio: audio, shabad: .init(source: shabad.source, number: shabad.number, line: line), name: name) else { continue }
            if share > 0.5 { rename(track: r.track, to: name + " ") ; rename(track: r.track, to: name) }
            let rows = shabad.lines.enumerated().map { i, l in [Double(l.id), Double(i * 5), Double(i * 5 + 5), 0, Double(i)] }
            _ = try? finish(r, result: .init(rows: rows, duration: seconds), lit: rows.count, total: rows.count, share: share)
        }
        if let audio = silence(61), let r = try? addPending(audio: audio, name: "Mataji", bani: 101, baniTitle: "Ramkali") {
            _ = try? finish(r, result: .init(rows: [], duration: 61), lit: 0, total: 1)
        }
    }
    #endif

    // MARK: A recording being made

    /// What a recording being made is of, kept beside its sound, so one cut off by iOS closing the app is found and
    /// saved at the next launch (#804 review, finding 3).
    struct Unfinished: Codable {
        var shabad: Recording.Shabad?
        var bani: Int?
        var baniTitle: String?
        let name: String
        let started: Date
    }

    private var unfinishedFolder: URL { root.appendingPathComponent("Unfinished", isDirectory: true) }

    /// The file a new recording is written to.
    func newFile(for what: Unfinished) throws -> URL {
        try FileManager.default.createDirectory(at: unfinishedFolder, withIntermediateDirectories: true)
        let file = unfinishedFolder.appendingPathComponent(UUID().uuidString + ".aac")
        try JSONEncoder().encode(what).write(to: file.deletingPathExtension().appendingPathExtension("json"), options: .atomic)
        return file
    }

    /// Saved, or thrown away: nothing of the recording being made is left.
    func clear(_ file: URL) {
        guard file.deletingLastPathComponent().lastPathComponent == "Unfinished" else {
            try? FileManager.default.removeItem(at: file)          // a chosen recording's temporary file
            return
        }
        for kind in ["aac", "m4a", "json"] { try? FileManager.default.removeItem(at: file.deletingPathExtension().appendingPathExtension(kind)) }
    }

    /// At launch: saves the recordings that were cut off, under the names they'd have had.
    func saveUnfinished() {
        // Once, at launch: a second iPad window opened later must not take the recording being made in the first.
        guard !savedUnfinished else { return }
        savedUnfinished = true
        load()
        let files = (try? FileManager.default.contentsOfDirectory(at: unfinishedFolder, includingPropertiesForKeys: nil)) ?? []
        for note in files where note.pathExtension == "json" {
            let sound = note.deletingPathExtension().appendingPathExtension("aac")
            guard let data = try? Data(contentsOf: note), let what = try? JSONDecoder().decode(Unfinished.self, from: data),
                  FileManager.default.fileExists(atPath: sound.path), let audio = try? RecordingFile.m4a(from: sound) else {
                // Nothing was recorded, or nothing that can be read.
                if ((try? sound.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) < 4_000 { clear(note) }
                continue
            }
            do {
                if let shabad = what.shabad {
                    try addPending(audio: audio, shabad: shabad, name: what.name)
                } else if let bani = what.bani {
                    // Part of a bani never takes the place of a whole recording by the same voice.
                    let taken = recording(voiceId: voiceId(forName: what.name), bani: bani) != nil
                    let name = taken ? what.name + ", " + what.started.formatted(.dateTime.month(.abbreviated).day()) : what.name
                    try addPending(audio: audio, name: name, bani: bani, baniTitle: what.baniTitle ?? "")
                }
                clear(note)
            } catch {}                      // the phone is full: tried again at the next launch
        }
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
