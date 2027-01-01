import SwiftUI
import UniformTypeIdentifiers

/// Record a shabad (#804, docs/record-shabad-spec.md): a sheet with the shabad's words, a clock, Pause and Finish,
/// then a name. From Find by listening it goes on with the microphone already on, and starts with what it had heard.
/// From a page it waits for Start, or takes a recording made earlier. Screens and words approved by Nikhil on
/// Dec 31, 2026.
///
/// The recording is saved the moment it's finished, under a name with the date, and its lines are timed from then
/// on. So closing the sheet at the name loses nothing.
struct RecordShabadView: View {
    enum Start {
        /// Kirtan is being sung: recording begins at once. The microphone is nil when the listening had ended.
        case kirtan(LiveMicrophone?)
        case page
    }

    /// Any line of the shabad.
    let lineId: Int
    let start: Start
    let dataService: DataService
    let playback: PlaybackService
    let theme: AppTheme
    /// Called with the recording once it's saved and named, as the sheet closes.
    let onSaved: (Int) -> Void

    @Environment(FamilyVoiceStore.self) private var family
    @Environment(KirtanModelStore.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @ScaledMetric(relativeTo: .title3) private var gurmukhiSize: CGFloat = 22

    private enum Step: Equatable {
        case recording
        /// A chosen recording being brought in.
        case bringingIn
        case naming(Int)
        /// Saved and named; its lines wait for the model to download.
        case needsModel(Int)
        /// A chosen file that can't be opened.
        case unreadable
        /// The recording is made and couldn't be saved (a full phone): its file is kept, to try again.
        case unsaved(URL)
        /// The microphone was handed over and there's no file to write to.
        case noFile
    }

    @State private var step: Step = .recording
    @State private var recorder = FamilyRecorder()
    @State private var name = ""
    @State private var choosing = false
    @State private var confirmDelete = false
    @State private var work: Task<Void, Never>?
    @State private var holder = UUID()
    @FocusState private var nameFocused: Bool
    @State private var nameSelected = false

    private var shabad: (source: String, number: Int, lines: [Line])? { dataService.shabad(containing: lineId) }
    private var isRecording: Bool { recorder.phase == .recording || recorder.phase == .paused }
    private var isKirtan: Bool { if case .kirtan = start { true } else { false } }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .recording: recording
                case .bringingIn: ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                case .naming(let track): naming(track)
                case .needsModel(let track): needsModel(track)
                case .unreadable: message("AmritBani can't open this recording. Try one from Voice Memos.") { step = .recording }
                case .unsaved(let url): message("This couldn't be saved. Try again.") { save(url) }
                case .noFile: message("This couldn't start. Try again.") { step = .recording; begin() }
                }
            }
            .background(theme.backgroundColor)
            .screenTitle(title, theme: theme)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { if isRecording || isUnsaved { confirmDelete = true } else { close() } } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
        }
        .interactiveDismissDisabled(isRecording || step != .recording)
        .onAppear {
            playback.hold(true, by: holder)
            guard case .kirtan(let microphone) = start, recorder.phase == .idle else { return }
            guard let microphone else { return begin() }
            if let file = newFile() {
                recorder.take(microphone, playback: playback, to: file)
            } else {
                microphone.stop()
                step = .noFile
            }
        }
        .onDisappear {
            playback.hold(false, by: holder)
            work?.cancel()
            recorder.finish()       // an iPad window closed in the middle: what's there is saved at the next launch
        }
        .onChange(of: recorder.phase) { if case .finished(let url) = recorder.phase { saveRecorded(url) } }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.audio]) { if case .success(let url) = $0 { bringIn(url) } }
        .confirmationDialog("Delete this recording?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { close() }
            Button("Keep recording", role: .cancel) {}
        }
    }

    private var isUnsaved: Bool { if case .unsaved = step { true } else { false } }

    private var title: LocalizedStringKey {
        switch step {
        case .naming: "Save the recording"
        case .recording where !isRecording && !isKirtan: "Record this shabad"
        default: "Recording"
        }
    }

    // MARK: Recording, with the shabad's words

    private var recording: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(shabad?.lines ?? []) { line in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(line.g)))
                                .font(GurmukhiFont.font(size: gurmukhiSize))
                                .foregroundStyle(theme.primaryTextColor)
                            if let under = line.lettersUnder {
                                Text(ReaderLogic.keepingDandasAttached(under))
                                    .font(.subheadline)
                                    .foregroundStyle(theme.secondaryTextColor)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(20)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            controls
                .tint(theme.accentColor)
                .padding(.vertical, 14)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
                .background(theme.cardBackgroundColor)
        }
    }

    @ViewBuilder
    private var controls: some View {
        VStack(spacing: 12) {
            if recorder.phase == .denied {
                Text("AmritBani needs the microphone to listen. Turn it on in Settings, AmritBani, Microphone.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(theme.primaryTextColor)
                Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                    .buttonStyle(.borderedProminent)
                    .filledLabel(theme)
            } else {
                Text(hint)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(theme.primaryTextColor)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { clock; buttons }
                    VStack(spacing: 10) { clock; HStack(spacing: 12) { buttons } }
                    VStack(spacing: 10) { clock; buttons }
                }
            }
        }
    }

    private var hint: LocalizedStringKey {
        if case .failed = recorder.phase { return "This couldn't start. Try again." }
        return isKirtan ? "Hold your iPhone near the kirtan." : "Tap Start when they begin."
    }

    @ViewBuilder
    private var clock: some View {
        if isRecording {
            HStack(spacing: 8) {
                if recorder.isResuming {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Circle()
                        .fill(recorder.phase == .recording ? Color.red : theme.secondaryTextColor)
                        .frame(width: 11, height: 11)
                        .accessibilityHidden(true)
                }
                Text(Duration.seconds(recorder.elapsed).formatted(.time(pattern: recorder.elapsed >= 3600 ? .hourMinuteSecond : .minuteSecond)))
                    .font(.title3.monospacedDigit())
                    .foregroundStyle(recorder.phase == .paused ? theme.secondaryTextColor : theme.primaryTextColor)
                    .accessibilityIdentifier("record.clock")
            }
        }
    }

    @ViewBuilder
    private var buttons: some View {
        switch recorder.phase {
        case .recording:
            Button("Pause") { recorder.pause() }
                .buttonStyle(.bordered)
                .borderedLabel(theme)
            Button("Finish") { recorder.finish() }
                .buttonStyle(.borderedProminent)
                .filledLabel(theme)
        case .paused:
            Button("Resume") { recorder.resume() }
                .buttonStyle(.borderedProminent)
                .filledLabel(theme)
                .disabled(recorder.isResuming)
            Button("Finish") { recorder.finish() }
                .buttonStyle(.bordered)
                .borderedLabel(theme)
        default:
            Button("Start") { begin() }
                .buttonStyle(.borderedProminent)
                .filledLabel(theme)
            if !isKirtan {
                Button("Choose a recording") { choosing = true }
                    .buttonStyle(.bordered)
                    .borderedLabel(theme)
            }
        }
    }

    private func begin() {
        guard let file = newFile() else {
            step = .noFile
            return
        }
        Task { await recorder.start(playback: playback, to: file) }
    }

    /// Where the recording is written, with what it's of beside it in case iOS closes the app before it's finished.
    private func newFile() -> URL? {
        guard let kept else { return nil }
        return try? family.newFile(for: .init(shabad: kept, name: givenName, started: Date()))
    }

    /// The shabad, as a recording keeps it.
    private var kept: FamilyVoiceStore.Recording.Shabad? { shabad.map { .init(source: $0.source, number: $0.number, line: lineId) } }

    // MARK: Saving

    /// The recording is over: its sound goes into the form it's kept in, and is saved.
    private func saveRecorded(_ sound: URL) {
        guard let audio = try? RecordingFile.m4a(from: sound) else {
            step = .unsaved(sound)
            return
        }
        save(audio)
    }

    /// "Kirtan, Dec 31, 2:14 PM", or "Shabad, ..." from a page.
    private var givenName: String {
        let now = Date()
        let when = now.formatted(.dateTime.month(.abbreviated).day()) + ", " + now.formatted(date: .omitted, time: .shortened)
        return isKirtan ? String(localized: "Kirtan, \(when)") : String(localized: "Shabad, \(when)")
    }

    private func save(_ audio: URL) {
        guard audio.pathExtension != "aac" else { return saveRecorded(audio) }
        guard let kept else { return }
        let given = givenName
        do {
            let saved = try family.addPending(audio: audio, shabad: kept, name: given)
            family.clear(audio)
            name = given
            step = .naming(saved.track)
            family.startTiming(track: saved.track, data: dataService, model: model)
        } catch {
            step = .unsaved(audio)
        }
    }

    private func bringIn(_ source: URL) {
        step = .bringingIn
        work = Task {
            let audio = await Task.detached(priority: .userInitiated) { try? FamilyVoiceStore.importAudio(from: source) }.value
            if Task.isCancelled {
                if let audio { try? FileManager.default.removeItem(at: audio) }
            } else if let audio {
                save(audio)
            } else {
                step = .unreadable
            }
        }
    }

    // MARK: The name

    private func naming(_ track: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Name")
                    .font(.headline)
                    .foregroundStyle(theme.primaryTextColor)
                    .accessibilityHidden(true)
                TextField("Name, like Mataji", text: $name)
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .onSubmit { finish(track) }
                    .textInputAutocapitalization(.words)
                    .foregroundStyle(theme.primaryTextColor)
                    .padding(12)
                    .frame(minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 10).fill(theme.cardBackgroundColor))
                    .accessibilityIdentifier("record.name")
                    .accessibilityLabel("Name")
                    // The name is there and selected, so Save works at once and typing replaces it (Nikhil, Dec 31).
                    .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { note in
                        guard !nameSelected, let field = note.object as? UITextField else { return }
                        nameSelected = true
                        DispatchQueue.main.async { field.selectAll(nil) }
                    }
                if !family.voices.isEmpty {
                    NameChips(names: family.voices.map(\.name), selected: name, theme: theme) { name = $0 }
                }
                if let r = family.recording(track: track) {
                    Text(verbatim: [RecordingWords.length(r.duration), dataService.pageTitle(line: lineId)].compactMap { $0 }.joined(separator: ", "))
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                Button("Save") { finish(track) }
                    .buttonStyle(.borderedProminent)
                    .filledLabel(theme)
                    .tint(theme.accentColor)
                    .accessibilityIdentifier("record.save")
            }
            .padding(20)
            .frame(maxWidth: 600, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .onAppear { nameFocused = true }
    }

    /// Save: the name if one was typed, then the download when the lines still need it.
    private func finish(_ track: Int) {
        nameFocused = false
        family.rename(track: track, to: name)
        if model.state == .ready { done(track) } else { step = .needsModel(track) }
    }

    private func done(_ track: Int) {
        onSaved(track)
        dismiss()
    }

    private func needsModel(_ track: Int) -> some View {
        ScrollView {
            LinesDownload(dataService: dataService, theme: theme)
                .padding(20)
                .frame(maxWidth: 600, alignment: .leading)
                .frame(maxWidth: .infinity)
        }
        .onChange(of: model.state) { if model.state == .ready { done(track) } }
    }

    private func message(_ text: LocalizedStringKey, retry: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(text).foregroundStyle(theme.primaryTextColor)
            Button("Try again", action: retry)
                .buttonStyle(.borderedProminent)
                .filledLabel(theme)
                .tint(theme.accentColor)
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Closing throws away only a recording still in progress, or one that couldn't be saved, after asking. A saved
    /// one keeps the name in the box.
    private func close() {
        switch step {
        case .unsaved(let url): family.clear(url)
        case .naming(let track):
            family.rename(track: track, to: name)
            onSaved(track)
        case .needsModel(let track): onSaved(track)
        case .recording: recorder.cancel()                  // Delete, or nothing started
        default: break
        }
        dismiss()
    }
}

/// The one-time download a recording's lines need, the same one Find by listening uses.
struct LinesDownload: View {
    let dataService: DataService
    let theme: AppTheme
    @Environment(KirtanModelStore.self) private var model
    @State private var shortOfSpace: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Getting the lines ready needs a one-time download of 128 MB, the same one Find by listening uses. The download uses Wi-Fi.")
                .foregroundStyle(theme.primaryTextColor)
            switch model.state {
            case .downloading(let share, let waiting):
                ProgressView(value: share).tint(theme.accentColor)
                Text(waiting ? String(localized: "Waiting for Wi-Fi") : String(localized: "Downloading, \(Int(share * 100))%"))
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryTextColor)
            case .compiling, .ready:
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
                .filledLabel(theme)
                .tint(theme.accentColor)
            }
        }
        .alert("Not enough space", isPresented: Binding(get: { shortOfSpace != nil }, set: { if !$0 { shortOfSpace = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shortOfSpace ?? "")
        }
    }
}
