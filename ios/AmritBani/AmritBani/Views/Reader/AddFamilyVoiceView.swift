import SwiftUI
import UniformTypeIdentifiers

/// Family voices (#667, docs/family-voice-spec.md): add a family member's recitation of a bani as a voice.
/// Who is reciting, then record with the bani's text on screen or choose a recording, then the phone works out
/// when each line starts (the kirtan model, downloaded once), then the new voice plays. Words approved by
/// Nikhil on Dec 1, 2026.
struct AddFamilyVoiceView: View {
    let baniId: Int
    let baniName: String
    let dataService: DataService
    let playback: PlaybackService
    let settings: AppSettings
    let theme: AppTheme
    /// Called with the new voice's number when it's ready, so the bani plays it.
    let onReady: (Int) -> Void

    @Environment(FamilyVoiceStore.self) private var family
    @Environment(KirtanModelStore.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @ScaledMetric(relativeTo: .title3) private var gurmukhiSize: CGFloat = 22

    enum Step: Equatable {
        case who
        case recording
        /// The recording is waiting for the model to download.
        case needsModel
        case timing(Double)
        case ready(voiceId: Int, lit: Int, total: Int)
        case failed(String)
    }

    @State private var step: Step = .who
    @State private var name = ""
    @State private var recorder = FamilyRecorder()
    @State private var choosing = false
    @State private var confirmReplace: Source?
    @State private var shortOfSpace: String?
    @State private var items: [ReaderItem] = []
    /// The audio waiting to be timed, and whether it came from Files.
    @State private var pending: (url: URL, imported: Bool)?
    @State private var work: Task<Void, Never>?

    enum Source: Identifiable {
        case record, choose
        var id: Self { self }
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .who: who
                case .recording: recording
                case .needsModel: needsModel
                case .timing(let share): timing(share)
                case .ready(_, let lit, let total): ready(lit: lit, total: total)
                case .failed(let message): failed(message)
                }
            }
            .background(theme.backgroundColor)
            .navigationTitle("Add a family voice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { close() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
        }
        .interactiveDismissDisabled(step != .who)
        .task {
            if let result = await dataService.readerItems(baniId: baniId, lengthIndex: settings.traditionLength.flagIndex) {
                items = result.items
            }
        }
        .task(id: model.state) {
            // The model arrived while a recording waited for it: carry on.
            if step == .needsModel, model.state == .ready { startTiming() }
        }
        .onChange(of: recorder.phase) {
            if case .finished(let url) = recorder.phase {
                pending = (url, false)
                startTiming()
            }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.audio]) { result in
            if case .success(let url) = result {
                pending = (url, true)
                startTiming()
            }
        }
        .alert(Text("\(trimmedName) already has a recording of \(baniName). Replace it?"),
               isPresented: Binding(get: { confirmReplace != nil }, set: { if !$0 { confirmReplace = nil } }),
               presenting: confirmReplace) { source in
            Button("Replace", role: .destructive) { go(source) }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Not enough space", isPresented: Binding(get: { shortOfSpace != nil }, set: { if !$0 { shortOfSpace = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shortOfSpace ?? "")
        }
    }

    // MARK: Who is reciting

    private var who: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Record someone in your family reciting \(baniName), or choose a recording you already have. AmritBani lights up each line as they recite it. The recording stays on this \(UIDevice.current.model) and in its iCloud backup.")
                    .foregroundStyle(theme.primaryTextColor)
                Text("Who is reciting?")
                    .font(.headline)
                    .foregroundStyle(theme.primaryTextColor)
                TextField("Name, like Mataji", text: $name)
                    .textInputAutocapitalization(.words)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(theme.cardBackgroundColor))
                if !family.voices.isEmpty {
                    // The family voices already added, to pick one rather than type it again.
                    FlowChips(names: family.voices.map(\.name), selected: trimmedName, theme: theme) { name = $0 }
                }
                HStack(spacing: 12) {
                    Button("Record now") { ask(.record) }
                        .buttonStyle(.borderedProminent)
                    Button("Choose a recording") { ask(.choose) }
                        .buttonStyle(.bordered)
                }
                .tint(theme.accentColor)
                .disabled(trimmedName.isEmpty)
            }
            .padding(20)
            .frame(maxWidth: 600, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    /// Asks before replacing this voice's recording of this bani (F3), then goes on.
    private func ask(_ source: Source) {
        if family.recording(voiceId: family.voiceId(forName: trimmedName), bani: baniId) != nil {
            confirmReplace = source
        } else {
            go(source)
        }
    }

    private func go(_ source: Source) {
        switch source {
        case .record: step = .recording
        case .choose: choosing = true
        }
    }

    // MARK: Recording, with the text to read from

    private var recording: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    Text("Tap Start, then recite from the text below. Tap Finish at the end.")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryTextColor)
                    ForEach(items) { item in
                        Text(ReaderLogic.displayGurmukhi(item.line.g))
                            .font(GurmukhiFont.font(size: gurmukhiSize))
                            .foregroundStyle(theme.primaryTextColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, item.shabadBreak ? 10 : 0)
                    }
                }
                .padding(20)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            controls
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(theme.cardBackgroundColor)
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch recorder.phase {
        case .denied:
            VStack(spacing: 10) {
                Text("AmritBani needs the microphone to listen. Turn it on in Settings, AmritBani, Microphone.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(theme.primaryTextColor)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 20)
        case .failed:
            Text("This couldn't start. Try again.")
                .foregroundStyle(theme.primaryTextColor)
        default:
            HStack(spacing: 16) {
                Text(clock(recorder.elapsed))
                    .font(.title3.monospacedDigit())
                    .foregroundStyle(theme.primaryTextColor)
                switch recorder.phase {
                case .recording:
                    Button("Pause") { recorder.pause() }
                        .buttonStyle(.bordered)
                    Button("Finish") { recorder.finish() }
                        .buttonStyle(.borderedProminent)
                case .paused:
                    Button("Resume") { recorder.resume() }
                        .buttonStyle(.bordered)
                    Button("Finish") { recorder.finish() }
                        .buttonStyle(.borderedProminent)
                default:
                    Button("Start") { Task { await recorder.start(playback: playback) } }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private func clock(_ seconds: Double) -> String {
        let s = Int(seconds)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }

    // MARK: The model, then the timing

    private var needsModel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Getting the lines ready needs a one-time download of 128 MB, the same one Find by listening uses. The download uses Wi-Fi.")
                .foregroundStyle(theme.primaryTextColor)
            switch model.state {
            case .downloading(let share, let waiting):
                ProgressView(value: share)
                    .tint(theme.accentColor)
                Text(waiting ? String(localized: "Waiting for Wi-Fi") : String(localized: "Downloading, \(Int(share * 100))%"))
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryTextColor)
            case .compiling:
                ProgressView()
            default:
                Button("Download") {
                    if let message = KirtanModelStore.shortOfSpace {
                        shortOfSpace = message
                    } else {
                        model.download(baseURL: dataService.audio?.baseUrl ?? "https://audio.amritbani.app/")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accentColor)
            }
            Spacer()
        }
        .padding(20)
    }

    private func timing(_ share: Double) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Getting the lines ready. This takes about a minute, longer for a long bani.")
                .foregroundStyle(theme.primaryTextColor)
            ProgressView(value: share)
                .tint(theme.accentColor)
            Spacer()
        }
        .padding(20)
    }

    /// Times the pending recording off the main thread, then saves it as this voice's recording of the bani.
    private func startTiming() {
        guard let pending else { return }
        guard model.state == .ready else {
            step = .needsModel
            return
        }
        step = .timing(0)
        let (compiled, vocab) = (model.compiledModel, model.vocabulary)
        let voiceName = trimmedName, bani = baniId
        let shownRows = Set(items.compactMap(\.baniRow)), total = items.count
        work = Task {
            guard let lines = await dataService.timingLines(baniId: bani) else {
                step = .failed(String(localized: "This couldn't start. Try again."))
                return
            }
            let outcome = await Task.detached(priority: .userInitiated) { () -> Result<(URL, FamilyVoiceTimer.Result), Error> in
                Result {
                    let audio = pending.imported ? try FamilyVoiceStore.importAudio(from: pending.url) : pending.url
                    let kirtan = try KirtanModel(compiledModel: compiled, vocabulary: vocab)
                    let result = try FamilyVoiceTimer.time(audio, lines: lines, model: kirtan) { share in
                        Task { @MainActor in if case .timing = step { step = .timing(share) } }
                    }
                    return (audio, result)
                }
            }.value
            guard !Task.isCancelled else {
                if case .success(let (audio, _)) = outcome { try? FileManager.default.removeItem(at: audio) }
                return
            }
            switch outcome {
            case .success(let (audio, result)):
                let lit = result.rows.filter { $0[3] == 0 && shownRows.contains(Int($0[4])) }.count
                do {
                    let saved = try family.save(audio: audio, name: voiceName, bani: bani, timing: result, lit: lit, total: total)
                    step = .ready(voiceId: saved.voiceId, lit: lit, total: total)
                } catch {
                    step = .failed(String(localized: "This couldn't start. Try again."))
                }
            case .failure:
                step = .failed(pending.imported ? String(localized: "AmritBani can't open this recording. Try one from Voice Memos.")
                                                : String(localized: "This couldn't start. Try again."))
            }
        }
    }

    // MARK: Done

    private func ready(lit: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // Most lines followed: say how many. Fewer than half: say the rest stay dark but it all plays.
            if lit * 2 >= total {
                Text("Ready. \(lit) of \(total) lines will light up as \(trimmedName) recites.")
                    .foregroundStyle(theme.primaryTextColor)
            } else {
                Text("AmritBani could follow \(lit) of \(total) lines. The others won't light up, but the whole recording plays.")
                    .foregroundStyle(theme.primaryTextColor)
            }
            Button("Done") {
                if case .ready(let voiceId, _, _) = step { onReady(voiceId) }
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.accentColor)
            Spacer()
        }
        .padding(20)
    }

    private func failed(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(message)
                .foregroundStyle(theme.primaryTextColor)
            Button("Close") { close() }
                .buttonStyle(.bordered)
                .tint(theme.accentColor)
            Spacer()
        }
        .padding(20)
    }

    /// Closing throws away a recording in progress, or one not yet saved, and stops any timing. A saved
    /// recording has already moved into Voices.
    private func close() {
        recorder.cancel()
        work?.cancel()
        let saved: Bool = if case .ready = step { true } else { false }
        if let pending, !pending.imported, !saved { try? FileManager.default.removeItem(at: pending.url) }
        dismiss()
    }
}

/// The family voices already added, as tappable names.
private struct FlowChips: View {
    let names: [String]
    let selected: String
    let theme: AppTheme
    let onPick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(names, id: \.self) { n in
                    let on = n.localizedCaseInsensitiveCompare(selected) == .orderedSame
                    Button(n) { onPick(n) }
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .foregroundStyle(on ? theme.onAccentColor : theme.accentColor)
                        .background(Capsule().fill(on ? theme.accentColor : theme.cardBackgroundColor))
                        .padding(.vertical, 4)
                }
            }
        }
    }
}
