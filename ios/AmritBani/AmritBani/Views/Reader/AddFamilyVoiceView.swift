import SwiftUI
import UniformTypeIdentifiers

/// Family voices (#667, docs/family-voice-spec.md): add a family member's recitation of a bani as a voice.
/// Who is reciting, then record with the bani's text on screen or choose a recording, then the phone works out
/// when each line starts (the kirtan model, downloaded once), then the new voice plays. Words approved by
/// Nikhil on Dec 1, 2026.
///
/// A finished or chosen recording is saved at once, before its timing (review finding 2). Closing the sheet
/// after that keeps it: it plays without the lit line until its timing is done, which is tried again at the next
/// launch. Only a recording still in progress can be thrown away, and the sheet asks first. One that couldn't be
/// saved (a full phone) is kept to try again, and one cut off by iOS closing the app is saved at the next launch
/// (#804 review).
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
        /// A chosen recording being brought in.
        case bringingIn
        /// The saved recording is waiting for the model to download.
        case needsModel
        case timing
        case ready(voiceId: Int, lit: Int, total: Int)
        /// `retry`: the recording is saved, and its timing can be tried again.
        case failed(String, retry: Bool)
        /// The recording is made and couldn't be saved: its file is kept, to try again.
        case unsaved(URL)
    }

    @State private var step: Step = .who
    @State private var name = ""
    @State private var recorder = FamilyRecorder()
    @State private var choosing = false
    @State private var confirmReplace: Source?
    @State private var confirmDelete = false
    @State private var shortOfSpace: String?
    @State private var items: [ReaderItem] = []
    /// The saved recording waiting to be timed.
    @State private var pendingTrack: Int?
    @State private var work: Task<Void, Never>?
    @State private var awake = UUID()

    enum Source: Identifiable {
        case record, choose
        var id: Self { self }
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isRecording: Bool { recorder.phase == .recording || recorder.phase == .paused }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .who: who
                case .recording: recording
                case .bringingIn, .timing: timing
                case .needsModel: needsModel
                case .ready(_, let lit, let total): ready(lit: lit, total: total)
                case .failed(let message, let retry): failed(message, retry: retry)
                case .unsaved(let audio): unsaved(audio)
                }
            }
            .background(theme.backgroundColor)
            .screenTitle("Add a family voice", theme: theme)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if isRecording || isUnsaved { confirmDelete = true } else { close() }
                    } label: { Image(systemName: "xmark") }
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
            // The model arrived while a saved recording waited for it: carry on.
            if step == .needsModel, model.state == .ready { startTiming() }
        }
        .onChange(of: recorder.phase) {
            if case .finished(let url) = recorder.phase { saveRecorded(url) }
        }
        .onAppear { playback.hold(true, by: awake) }
        .onDisappear {
            playback.hold(false, by: awake)
            work?.cancel()
            ScreenAwake.set(false, for: awake)
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.audio]) { result in
            if case .success(let url) = result { bringIn(url) }
        }
        .alert(Text("\(trimmedName) already has a recording of \(baniName). Replace it?"),
               isPresented: Binding(get: { confirmReplace != nil }, set: { if !$0 { confirmReplace = nil } }),
               presenting: confirmReplace) { source in
            Button("Replace", role: .destructive) { go(source) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this recording?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { close() }
            Button("Keep recording", role: .cancel) {}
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
                    NameChips(names: family.voices.map(\.name), selected: trimmedName, theme: theme) { name = $0 }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { recordButton; chooseButton }
                    VStack(alignment: .leading, spacing: 12) { recordButton; chooseButton }
                }
                .tint(theme.accentColor)
                .disabled(trimmedName.isEmpty)
            }
            .padding(20)
            .frame(maxWidth: 600, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private var recordButton: some View {
        Button("Record now") { ask(.record) }
            .buttonStyle(.borderedProminent)
            .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
    }

    private var chooseButton: some View {
        Button("Choose a recording") { ask(.choose) }
            .buttonStyle(.bordered)
            .borderedLabel(theme)                   // readable on the button's light fill (#714)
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
                .padding(.horizontal, 20)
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
                .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
            }
        default:
            VStack(spacing: 10) {
                if case .failed = recorder.phase {
                    Text("This couldn't start. Try again.")
                        .foregroundStyle(theme.primaryTextColor)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { clockText; recordingButtons }
                    VStack(spacing: 10) { clockText; HStack(spacing: 12) { recordingButtons } }
                }
            }
        }
    }

    private var clockText: some View {
        // Paused, the clock goes quiet, so it's plain the recording is waiting for Resume (review finding 8).
        HStack(spacing: 8) {
            if recorder.isResuming {
                ProgressView()
                    .controlSize(.small)
            }
            Text(clock(recorder.elapsed))
                .font(.title3.monospacedDigit())
                .foregroundStyle(recorder.phase == .paused ? theme.secondaryTextColor : theme.primaryTextColor)
        }
    }

    @ViewBuilder
    private var recordingButtons: some View {
        switch recorder.phase {
        case .recording:
            Button("Pause") { recorder.pause() }
                .buttonStyle(.bordered)
                .borderedLabel(theme)                   // readable on the button's light fill (#714)
            Button("Finish") { recorder.finish() }
                .buttonStyle(.borderedProminent)
                .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
        case .paused:
            Button("Resume") { recorder.resume() }
                .buttonStyle(.borderedProminent)
                .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
                .disabled(recorder.isResuming)
            Button("Finish") { recorder.finish() }
                .buttonStyle(.bordered)
                .borderedLabel(theme)                   // readable on the button's light fill (#714)
        default:
            Button("Start") { begin() }
                .buttonStyle(.borderedProminent)
                .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
        }
    }

    private func clock(_ seconds: Double) -> String {
        let s = Int(seconds)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }

    // MARK: Saving, then the model, then the timing

    private func begin() {
        guard let file = try? family.newFile(for: .init(bani: baniId, baniTitle: baniTitle, name: trimmedName, started: Date())) else {
            step = .failed(String(localized: "This couldn't start. Try again."), retry: false)
            return
        }
        Task { await recorder.start(playback: playback, to: file) }
    }

    private var baniTitle: String { dataService.baniSummary(id: baniId)?.englishName ?? baniName }
    private var isUnsaved: Bool { if case .unsaved = step { true } else { false } }

    /// The recording is over: its sound goes into the form it's kept in, and is saved.
    private func saveRecorded(_ sound: URL) {
        guard let audio = try? RecordingFile.m4a(from: sound) else {
            step = .unsaved(sound)
            return
        }
        save(audio)
    }

    /// The finished recording, saved at once as this voice's recording of the bani, then timed.
    private func save(_ audio: URL) {
        guard audio.pathExtension != "aac" else { return saveRecorded(audio) }
        do {
            // The recording it replaces stops first if it's playing or queued (review finding 4).
            if let old = family.recording(voiceId: family.voiceId(forName: trimmedName), bani: baniId),
               playback.items.contains(where: { $0.track.track == old.track }) {
                playback.stop()
            }
            pendingTrack = try family.addPending(audio: audio, name: trimmedName, bani: baniId, baniTitle: baniTitle).track
            family.clear(audio)
            startTiming()
        } catch {
            step = .unsaved(audio)
        }
    }

    /// A chosen recording: brought in as AAC off the main thread, then saved.
    private func bringIn(_ source: URL) {
        step = .bringingIn
        work = Task {
            let converted = await Task.detached(priority: .userInitiated) { try? FamilyVoiceStore.importAudio(from: source) }.value
            // The sheet was closed meanwhile: nothing is saved or replaced. The file it came from is untouched.
            if Task.isCancelled {
                if let converted { try? FileManager.default.removeItem(at: converted) }
                return
            }
            guard let converted else {
                step = .failed(String(localized: "AmritBani can't open this recording. Try one from Voice Memos."), retry: false)
                return
            }
            save(converted)
        }
    }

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
                .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
                .tint(theme.accentColor)
            }
            Spacer()
        }
        .padding(20)
    }

    private var timing: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Getting the lines ready. This takes about a minute, longer for a long bani.")
                .foregroundStyle(theme.primaryTextColor)
            ProgressView(value: pendingTrack.flatMap { family.timingShare[$0] } ?? 0)
                .tint(theme.accentColor)
            Spacer()
        }
        .padding(20)
    }

    /// Times the saved recording. The screen stays on meanwhile, so a long timing isn't stopped by the phone
    /// locking (review finding 7).
    private func startTiming() {
        guard let track = pendingTrack else { return }
        guard model.state == .ready else {
            step = .needsModel
            return
        }
        step = .timing
        ScreenAwake.set(true, for: awake)
        // Nil, for every row, when the bani's lines aren't in yet: counted over none, the voice would play dark.
        let shownRows = items.isEmpty ? nil : Set(items.compactMap(\.baniRow))
        work = Task {
            defer { ScreenAwake.set(false, for: awake) }
            do {
                let began = Date()
                let r = try await family.time(track: track, data: dataService, model: model, shownRows: shownRows)
                #if DEBUG
                // Test aid for the phone round: how long the timing took on the iPhone.
                DebugLog.append("family-timing.jsonl", ["track": r.track, "bani": r.bani, "seconds": Date().timeIntervalSince(began),
                                                         "duration": r.duration, "lit": r.lit, "total": r.total])
                #endif
                // Counted over the lines on screen, also when the timing had been started without them.
                let lit = shownRows.map { rows in Set(dataService.timing(track: track).filter { $0.passed && rows.contains($0.row) }.map(\.row)).count } ?? r.lit
                step = .ready(voiceId: r.voiceId, lit: lit, total: shownRows?.count ?? r.total)
            } catch {
                step = .failed(String(localized: "This couldn't start. Try again."), retry: true)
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
            .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
            .tint(theme.accentColor)
            Spacer()
        }
        .padding(20)
    }

    private func failed(_ message: String, retry: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(message)
                .foregroundStyle(theme.primaryTextColor)
            HStack(spacing: 12) {
                if retry {
                    Button("Try again") { startTiming() }
                        .buttonStyle(.borderedProminent)
                        .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
                }
                Button("Close") { close() }
                    .buttonStyle(.bordered)
                    .borderedLabel(theme)                   // readable on the button's light fill (#714)
            }
            .tint(theme.accentColor)
            Spacer()
        }
        .padding(20)
    }

    private func unsaved(_ audio: URL) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("This couldn't be saved. Try again.")
                .foregroundStyle(theme.primaryTextColor)
            Button("Try again") { save(audio) }
                .buttonStyle(.borderedProminent)
                .filledLabel(theme)
                .tint(theme.accentColor)
            Spacer()
        }
        .padding(20)
    }

    /// Closing throws away only a recording still in progress (after asking). A saved one stays, and a timing
    /// under way goes on.
    private func close() {
        recorder.cancel()
        if case .unsaved(let audio) = step { family.clear(audio) }
        work?.cancel()
        ScreenAwake.set(false, for: awake)
        dismiss()
    }
}

/// The family voices already added, as tappable names.
struct NameChips: View {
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
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}
