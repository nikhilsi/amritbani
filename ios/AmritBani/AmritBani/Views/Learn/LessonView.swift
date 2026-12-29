import SwiftUI

/// Learn's lesson screen (#645, docs/learn-spec.md "The lesson"): line by line, hear the voice, recite, see each
/// word's mark and one tip; then once from memory with only the first letters. Words approved by Nikhil on Dec 1,
/// 2026.
struct LessonView: View {
    let baniId: Int
    let baniName: String
    let lines: [LearnLesson.LessonLine]
    let startIndex: Int
    let track: AudioTrack
    let dataService: DataService
    let playback: PlaybackService
    let theme: AppTheme

    @Environment(KirtanModelStore.self) private var model
    @Environment(FamilyVoiceStore.self) private var family
    @Environment(LearnProgress.self) private var progress
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("hasSeenNotChecked") private var hasSeenNotChecked = false
    @ScaledMetric(relativeTo: .title2) private var gurmukhiSize: CGFloat = 28
    @ScaledMetric(relativeTo: .title) private var micSize: CGFloat = 72

    @State private var lesson: LearnLesson?
    @State private var holdId = UUID()
    /// While a catalog voice's recording downloads: the share done, and whether it waits for Wi-Fi.
    @State private var recordingShare: Double?
    @State private var recordingWaitsForWiFi = false
    @State private var couldntStart = false
    @State private var shortOfSpace: String?

    var body: some View {
        NavigationStack {
            Group {
                if model.state != .ready {
                    modelDownload
                } else if lesson == nil, let share = recordingShare {
                    // The voice's recording, downloading before the lesson (review finding 4).
                    VStack(alignment: .leading, spacing: 8) {
                        ProgressView(value: share)
                            .tint(theme.accentColor)
                        Text(recordingWaitsForWiFi ? String(localized: "Waiting for Wi-Fi") : String(localized: "Downloading, \(Int(share * 100))%"))
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryTextColor)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else if couldntStart {
                    Text("This couldn't start. Try again.")
                        .foregroundStyle(theme.primaryTextColor)
                        .padding(20)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else if let lesson {
                    lessonBody(lesson)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(theme.backgroundColor)
            .screenTitle(baniName, theme: theme)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
        }
        .task(id: model.state) {
            guard model.state == .ready, lesson == nil else { return }
            guard let file = await recordingFile() else {
                couldntStart = true
                return
            }
            let l = LearnLesson(baniId: baniId, lines: lines, startIndex: startIndex, audioFile: file, progress: progress, playback: playback)
            lesson = l
            await l.open(store: model)
        }
        .onAppear { playback.hold(true, by: holdId) }
        .onDisappear {
            lesson?.close()
            playback.hold(false, by: holdId)
        }
        .alert("Not enough space", isPresented: Binding(get: { shortOfSpace != nil }, set: { if !$0 { shortOfSpace = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shortOfSpace ?? "")
        }
    }

    /// The voice's recording on the phone: a family voice's file, or a catalog recording, downloaded first when
    /// it isn't there yet (L3), with its progress. A download that ends without the file says so at once; one
    /// left to the background session (Wi-Fi only) says it's waiting for Wi-Fi (review finding 4).
    private func recordingFile() async -> URL? {
        if FamilyVoiceStore.isFamily(track.track) { return family.fileURL(track: track.track) }
        let downloads = playback.downloads
        if let local = downloads.localURL(for: track) { return local }
        guard let base = dataService.audio?.baseUrl else { return nil }
        recordingShare = 0
        defer { recordingShare = nil }
        downloads.download([track], baseURL: base)
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(400))
            if let local = downloads.localURL(for: track) { return local }
            // In the background session (Settings, Downloads), which runs on Wi-Fi only.
            let queued = downloads.queued.contains(track.track)
            recordingWaitsForWiFi = queued && !downloads.onWiFi && !downloads.downloading.contains(track.track)
            if let share = downloads.progress(for: track) { recordingShare = share }
            if !queued, !downloads.downloading.contains(track.track) { return nil }     // it ended without the file
        }
        return nil
    }

    // MARK: The model, the first time

    private var modelDownload: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Learn needs a one-time download of 128 MB, the same one Find by listening uses. The download uses Wi-Fi.")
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

    // MARK: The lesson

    @ViewBuilder
    private func lessonBody(_ lesson: LearnLesson) -> some View {
        switch lesson.phase {
        case .denied:
            VStack(alignment: .leading, spacing: 16) {
                Text("AmritBani needs the microphone to listen. Turn it on in Settings, AmritBani, Microphone.")
                    .foregroundStyle(theme.primaryTextColor)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(.borderedProminent)
                .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
                .tint(theme.accentColor)
                Spacer()
            }
            .padding(20)
        case .failed:
            VStack(alignment: .leading, spacing: 16) {
                Text("This couldn't start. Try again.")
                    .foregroundStyle(theme.primaryTextColor)
                Spacer()
            }
            .padding(20)
        case .finished:
            VStack(alignment: .leading, spacing: 16) {
                Text("That's the end of \(baniName).")
                    .foregroundStyle(theme.primaryTextColor)
                Button("Close") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
                    .tint(theme.accentColor)
                Spacer()
            }
            .padding(20)
        default:
            if let line = lesson.current { linePage(lesson, line) }
        }
    }

    private func linePage(_ lesson: LearnLesson, _ line: LearnLesson.LessonLine) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(verbatim: "\(lesson.index + 1) / \(lesson.lines.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(theme.secondaryTextColor)
                    .accessibilityHidden(true)
                // From memory, only the first letters show until the take is marked.
                let hide = lesson.memory && lesson.phase != .scored
                Text(hide ? LearnScorer.firstLetters(line.line.g) : ReaderLogic.displayGurmukhi(line.line.g))
                    .font(GurmukhiFont.font(size: gurmukhiSize))
                    .foregroundStyle(theme.primaryTextColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !hide { markedWords(lesson, line) }
                guidance(lesson, line)
                microphone(lesson)
                    .frame(maxWidth: .infinity)
                buttons(lesson)
            }
            .padding(20)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    /// The Roman words, each with its mark after a take: a symbol as well as a color (L5, GitaVani 6.4).
    private func markedWords(_ lesson: LearnLesson, _ line: LearnLesson.LessonLine) -> some View {
        let marked = !lesson.marks.isEmpty
        return VStack(alignment: .leading, spacing: 8) {
            WordFlow(spacing: 10) {
                ForEach(Array(line.words.enumerated()), id: \.offset) { k, word in
                    let mark = marked && lesson.marks.indices.contains(k) ? lesson.marks[k] : nil
                    HStack(spacing: 4) {
                        if let mark { Image(systemName: symbol(mark)).foregroundStyle(color(mark)).accessibilityHidden(true) }
                        Text(verbatim: word)
                            .foregroundStyle(mark.map(color) ?? theme.secondaryTextColor)
                    }
                    .font(.body.weight(marked ? .medium : .regular))
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(mark.map(markName) ?? "")
                }
            }
            if marked {
                let checked = lesson.marks.filter { $0 != .notChecked }.count
                Text("\(checked) of \(lesson.marks.count) words checked")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryTextColor)
                if lesson.marks.contains(.notChecked), !hasSeenNotChecked {
                    Text("Not checked: AmritBani can't hear this word reliably yet.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                        .onDisappear { hasSeenNotChecked = true }
                }
            }
        }
    }

    private func symbol(_ mark: LearnScorer.Mark) -> String {
        switch mark {
        case .right: "checkmark.circle.fill"
        case .slipped, .skipped: "exclamationmark.circle.fill"
        case .notChecked: "circle"
        }
    }

    private func color(_ mark: LearnScorer.Mark) -> Color {
        switch mark {
        case .right: theme.accentColor
        case .slipped, .skipped: theme.slippedColor
        case .notChecked: theme.secondaryTextColor
        }
    }

    private func markName(_ mark: LearnScorer.Mark) -> String {
        switch mark {
        case .right: String(localized: "Right")
        case .slipped, .skipped: String(localized: "Slipped")
        case .notChecked: String(localized: "Not checked")
        }
    }

    /// What to do now, or the try's one tip.
    @ViewBuilder
    private func guidance(_ lesson: LearnLesson, _ line: LearnLesson.LessonLine) -> some View {
        Group {
            if lesson.phase == .recording {
                Text("Listening. Tap again when you finish.")
            } else if lesson.startError {
                Text("This couldn't start. Try again.")
            } else if lesson.phase == .scored, let tip = lesson.tip {
                switch tip {
                case .skipped(let k): Text("You skipped \(line.name(k)).")
                case .slipped(let k): Text("Listen again to \(line.name(k)).")
                case .endedEarly: Text("That take didn't finish. Try the whole line.")
                case .nothingHeard: Text("AmritBani didn't hear that. Try again, a little closer to your \(UIDevice.current.model).")
                case .cantCheck: Text("Not checked: AmritBani can't hear this word reliably yet.")
                case .allRight:
                    if lesson.learnedNow { Text("Learned. Next line when you're ready.") } else { Text("All words right. Next line when you're ready.") }
                }
            } else if lesson.memory {
                Text("Now from memory. Only the first letters show.")
            } else {
                Text("Listen, then tap the microphone and recite the line.")
            }
        }
        .foregroundStyle(theme.primaryTextColor)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func microphone(_ lesson: LearnLesson) -> some View {
        let recording = lesson.phase == .recording
        return Button { lesson.toggleTake() } label: {
            Image(systemName: recording ? "stop.fill" : "mic.fill")
                .font(.system(size: micSize * 0.4, weight: .semibold))
                .foregroundStyle(theme.onAccentColor)
                .frame(width: micSize, height: micSize)
                .background(Circle().fill(theme.accentColor))
        }
        .disabled(lesson.phase == .preparing || lesson.phase == .scoring)
        .opacity(lesson.phase == .preparing || lesson.phase == .scoring ? 0.5 : 1)
        .accessibilityLabel(recording ? Text("Listening. Tap again when you finish.")
                            : lesson.memory ? Text("Now from memory. Only the first letters show.")
                            : Text("Listen, then tap the microphone and recite the line."))
    }

    private func buttons(_ lesson: LearnLesson) -> some View {
        WordFlow(spacing: 10) {
            Button("Hear again") { lesson.hear() }
                .buttonStyle(.bordered)
                .borderedLabel(theme)                   // readable on the button's light fill (#714)
                .disabled(lesson.phase != .ready && lesson.phase != .scored)
            if lesson.phase == .scored {
                Button("Try again") { lesson.tryAgain() }
                    .buttonStyle(.bordered)
                    .borderedLabel(theme)                   // readable on the button's light fill (#714)
                if !lesson.memory {
                    Button("From memory") { lesson.fromMemory() }
                        .buttonStyle(.bordered)
                        .borderedLabel(theme)                   // readable on the button's light fill (#714)
                }
            }
            Button("Next line") { lesson.next() }
                .buttonStyle(lesson.tip == .allRight ? AnyPrimitiveButtonStyle(.borderedProminent) : AnyPrimitiveButtonStyle(.bordered))
                .modifier(ButtonLabel(color: lesson.tip == .allRight ? theme.onAccentColor : theme.primaryTextColor))   // readable either way, gray when disabled (#714)
                .disabled(lesson.phase == .recording || lesson.phase == .scoring || lesson.phase == .preparing)
        }
        .tint(theme.accentColor)
    }
}

/// A wrapper so a button can switch between two built-in styles.
private struct AnyPrimitiveButtonStyle: PrimitiveButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: PrimitiveButtonStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

/// Lays its children out left to right, wrapping onto new rows, for words and buttons at any text size.
private struct WordFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0, x + s.width > width {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += s.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, s.height)
        }
        return CGSize(width: min(widest, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX, x + s.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
        }
    }
}
