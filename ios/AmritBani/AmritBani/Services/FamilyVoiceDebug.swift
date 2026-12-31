#if DEBUG
import Foundation

/// Test aid for family voices (#667): launch with "-ABTimeVoice <audio file> <bani ID> <catalog track>" to bring
/// the file in as the family voice "Test", time it on the phone, and compare its line starts with the catalog
/// track's (Khalis's hand-made starts for its own recordings). Writes the result to
/// Library/Caches/family-voice-check.json.
enum FamilyVoiceDebug {
    static func runIfAsked(data: DataService, family: FamilyVoiceStore, model: KirtanModelStore) async {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-ABTimeVoice"), i + 3 < args.count,
              let bani = Int(args[i + 2]), let catalogTrack = Int(args[i + 3]) else { return }
        write(["waiting": model.state == .ready ? "lines" : "model"])
        var lines: [FamilyVoiceTimer.Line]?
        for _ in 0..<60 where lines == nil {                  // the text index loads after launch
            if model.state == .ready { lines = await data.timingLines(baniId: bani) }
            if lines == nil { try? await Task.sleep(for: .seconds(1)) }
        }
        guard let lines else {
            write(["error": "no lines or no model"])
            return
        }
        write(["started": Date().timeIntervalSince1970, "lines": lines.count])
        let source = URL(fileURLWithPath: args[i + 1])
        let began = Date()
        do {
            guard let audio = await Task.detached(priority: .userInitiated, operation: { try? FamilyVoiceStore.importAudio(from: source) }).value else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let pending = try family.addPending(audio: audio, name: "Test", bani: bani, baniTitle: "Bani \(bani)")
            let saved = try await family.time(track: pending.track, data: data, model: model)
            let seconds = Date().timeIntervalSince(began)
            let rows = (try? JSONSerialization.jsonObject(with: Data(contentsOf: family.fileURL(track: saved.track)!
                .deletingLastPathComponent().appendingPathComponent("\(saved.track).json"))) as? [String: Any])?["lines"] as? [[Double]] ?? []
            let passed = rows.filter { $0[3] == 0 }
            let catalog = Dictionary(data.timing(track: catalogTrack).filter(\.passed).map { ($0.row, $0.start) }, uniquingKeysWith: { a, _ in a })
            let errors = passed.compactMap { row in catalog[Int(row[4])].map { abs(row[1] - $0) } }.sorted()
            let report: [String: Any] = [
                "track": saved.track, "seconds": seconds, "duration": saved.duration, "rows": rows.count,
                "passed": passed.count, "lines": lines.count, "withWords": passed.filter { $0.count > 5 }.count,
                "compared": errors.count, "median": errors.isEmpty ? -1 : errors[errors.count / 2],
                "within1s": errors.isEmpty ? 0 : Double(errors.filter { $0 <= 1 }.count) / Double(errors.count),
            ]
            write(report)
        } catch {
            write(["error": error.localizedDescription])
        }
    }

    /// Test aid (#804): launch with "-ABAddRecording <audio file> <line ID> <name>" to bring the file in as a recording
    /// of that line's shabad and time it. "-ABClearRecordings" removes every recording first.
    static func addRecordingIfAsked(data: DataService, family: FamilyVoiceStore, model: KirtanModelStore) async {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-ABSampleRecordings") {
            await data.ready()
            family.addSamples(data: data)
        }
        if args.contains("-ABClearRecordings") { family.recordings.forEach { family.remove(track: $0.track) } }
        guard let i = args.firstIndex(of: "-ABAddRecording"), i + 3 < args.count, let line = Int(args[i + 2]) else { return }
        await data.ready()
        let source = URL(fileURLWithPath: args[i + 1])
        guard let shabad = data.shabad(containing: line),
              let audio = await Task.detached(priority: .userInitiated, operation: { try? FamilyVoiceStore.importAudio(from: source) }).value,
              let r = try? family.addPending(audio: audio, shabad: .init(source: shabad.source, number: shabad.number, line: line), name: args[i + 3]) else {
            write(["error": "couldn't bring it in"])
            return
        }
        family.rename(track: r.track, to: args[i + 3])
        if args.contains("-ABDownloadModel"), model.state == .absent {
            model.download(baseURL: data.audio?.baseUrl ?? "https://audio.amritbani.app/")       // timed when it arrives
            return
        }
        let began = Date()
        do {
            let saved = try await family.time(track: r.track, data: data, model: model)
            let rows = data.timing(track: r.track).map { [Double($0.row), $0.start, $0.end, $0.passed ? 0 : 1] }
            write(["track": saved.track, "seconds": Date().timeIntervalSince(began), "duration": saved.duration,
                   "lit": saved.lit, "total": saved.total, "share": saved.litShare ?? 0, "rows": rows])
        } catch {
            write(["error": error.localizedDescription])
        }
    }

    private static func write(_ report: [String: Any]) {
        let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("family-voice-check.json")
        try? JSONSerialization.data(withJSONObject: report, options: .prettyPrinted).write(to: url)
    }
}
#endif
