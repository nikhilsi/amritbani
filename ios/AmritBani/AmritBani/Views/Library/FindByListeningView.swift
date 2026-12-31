import SwiftUI

/// Find by listening (#689, docs/listen-spec.md): hears kirtan playing nearby and offers the three most likely
/// shabads. The listener taps one to open it (S1, Nikhil Dec 1: "yes, always tap"). The first time, the
/// kirtan model downloads once (128 MB, Wi-Fi). Words approved by Nikhil on Dec 1, 2026.
struct FindByListeningView: View {
    let dataService: DataService
    let playback: PlaybackService
    let theme: AppTheme
    let navigate: (Route) -> Void

    @Environment(KirtanModelStore.self) private var store
    @Environment(KirtanListener.self) private var listener
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    /// Whether this showing of the sheet has started its listen: it starts one on its own, once.
    @State private var started = false
    @State private var shortOfSpace: String?
    /// Record was tapped on a result (#804): the sheet goes on as the recording's.
    @State private var recording: KirtanRecording?

    private struct KirtanRecording { let lineId: Int; let microphone: LiveMicrophone? }
    @ScaledMetric(relativeTo: .title3) private var gurmukhiSize: CGFloat = 20

    var body: some View {
        if let recording {
            RecordShabadView(lineId: recording.lineId, start: .kirtan(recording.microphone), dataService: dataService, playback: playback,
                             theme: theme) { navigate(.recording($0, play: false)) }
        } else {
            finding
        }
    }

    private var finding: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if store.state == .ready {
                        listening
                    } else {
                        download
                    }
                }
                .padding(20)
                .frame(maxWidth: 600, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(theme.backgroundColor)
            .screenTitle("Find by listening", theme: theme)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
        }
        .task(id: [store.state == .ready, scenePhase == .active]) {
            // Each time the sheet opens, a fresh listen starts once the model is ready, and only with the app in
            // front: a download that finishes while the listener is in another app must not turn the
            // microphone on there. After that, listening again is the listener's tap.
            guard store.state == .ready, scenePhase == .active, !started else { return }
            started = true
            if listener.phase != .listening, listener.phase != .preparing { await start() }
        }
        .onDisappear { listener.stop() }
        // Leaving the app during the download closes the sheet, so a download that finishes meanwhile doesn't
        // turn the microphone on whenever the app is next opened (re-review finding 8). The download goes on.
        .onChange(of: scenePhase) {
            if scenePhase == .background, store.state != .ready { dismiss() }
        }
        .alert("Not enough space", isPresented: Binding(get: { shortOfSpace != nil }, set: { if !$0 { shortOfSpace = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shortOfSpace ?? "")
        }
        #if DEBUG
        // Test aid: launch with "-ABDownloadModel" to start the model's download as the sheet opens.
        .task {
            if ProcessInfo.processInfo.arguments.contains("-ABDownloadModel"), store.state == .absent {
                store.download(baseURL: dataService.audio?.baseUrl ?? "https://audio.amritbani.app/")
            }
        }
        #endif
    }

    // MARK: The download, the first time

    @ViewBuilder
    private var download: some View {
        Text("This needs a one-time download of 128 MB. It finds the shabad from kirtan playing near you. The download uses Wi-Fi.")
            .foregroundStyle(theme.primaryTextColor)
        switch store.state {
        case .downloading(let share, let waiting):
            VStack(alignment: .leading, spacing: 8) {
                ProgressView(value: share)
                    .tint(theme.accentColor)
                Text(waiting ? String(localized: "Waiting for Wi-Fi") : String(localized: "Downloading, \(Int(share * 100))%"))
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryTextColor)
            }
        case .compiling:
            ProgressView()
        default:
            if case .failed = store.state {
                Text("This couldn't start. Try again.")
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryTextColor)
            }
            HStack(spacing: 12) {
                Button("Download") {
                    if let message = KirtanModelStore.shortOfSpace {
                        shortOfSpace = message
                    } else {
                        store.download(baseURL: dataService.audio?.baseUrl ?? "https://audio.amritbani.app/")
                    }
                }
                    .buttonStyle(.borderedProminent)
                    .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
                    .tint(theme.accentColor)
                Button("Not now") { dismiss() }
                    .buttonStyle(.bordered)
                    .borderedLabel(theme)                   // readable on the button's light fill (#714)
            }
        }
    }

    // MARK: Listening

    @ViewBuilder
    private var listening: some View {
        switch listener.phase {
        case .denied:
            Text("AmritBani needs the microphone to listen. Turn it on in Settings, AmritBani, Microphone.")
                .foregroundStyle(theme.primaryTextColor)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
            .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
            .tint(theme.accentColor)
        case .failed:
            Text("This couldn't start. Try again.")
                .foregroundStyle(theme.primaryTextColor)
            againButton
        case .idle, .preparing:
            ProgressView()
                .frame(maxWidth: .infinity)
        case .listening, .finished:
            if listener.phase == .listening {
                HStack(spacing: 10) {
                    Image(systemName: "waveform")
                        .symbolEffect(.variableColor.iterative, options: .repeating)
                        .foregroundStyle(theme.accentColor)
                    Text("Listening. Hold your iPhone near the kirtan.")
                        .foregroundStyle(theme.primaryTextColor)
                }
            }
            if !listener.results.isEmpty {
                Text("Tap the shabad being sung")
                    .font(.headline)
                    .foregroundStyle(theme.primaryTextColor)
                VStack(spacing: 10) {
                    ForEach(listener.results, id: \.shabad) { result in
                        row(result, likely: listener.likely?.shabad == result.shabad)
                    }
                }
                // Rows move rather than jump when the order changes, so the change is seen before a tap.
                .animation(.default, value: listener.results.map(\.shabad))
            }
            if listener.phase == .listening {
                Button("Stop") { listener.stop() }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accentColor)
                    .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
            } else {
                // Only when nothing stood out in the whole listen, not just in its last look (review finding 7),
                // and only after a look was taken: a listen stopped in its first seconds just offers Try again.
                if !listener.wasLikely, listener.looked {
                    Text("No shabad stood out. Try holding your iPhone closer to the sound, then listen again.")
                        .foregroundStyle(theme.secondaryTextColor)
                }
                againButton
            }
        }
    }

    private var againButton: some View {
        Button("Try again") { Task { await start() } }
            .buttonStyle(.borderedProminent)
            .filledLabel(theme)                     // readable on the accent, gray when disabled (#714)
            .tint(theme.accentColor)
    }

    /// A result: tapping it opens its page, and Record starts recording it (#804).
    private func row(_ result: KirtanSearch.Result, likely: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { open(result) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    if likely {
                        Text("Likely")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.onAccentColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(theme.accentColor))
                    }
                    if let line = dataService.line(id: result.lineId) {
                        Text(ReaderLogic.displayGurmukhi(line.g))
                            .font(GurmukhiFont.font(size: gurmukhiSize))
                            .foregroundStyle(theme.primaryTextColor)
                            .multilineTextAlignment(.leading)
                        if let under = line.lettersUnder {
                            Text(under)
                                .font(.footnote)
                                .foregroundStyle(theme.secondaryTextColor)
                                .multilineTextAlignment(.leading)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // VoiceOver reads the Roman letters and the place, as in the readers (spec 3.2).
            .accessibilityLabel(Text(verbatim: [likely ? String(localized: "Likely") : nil, dataService.line(id: result.lineId)?.r, dataService.pageTitle(line: result.lineId)].compactMap { $0 }.joined(separator: ". ")))
            .accessibilityIdentifier(likely ? "listen.result.likely" : "listen.result")
            HStack {
                if let place = dataService.pageTitle(line: result.lineId) {
                    Text(place)
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                        .accessibilityHidden(true)          // in the result's own label
                }
                Spacer(minLength: 8)
                Button { record(result) } label: {
                    HStack(spacing: 7) {
                        Circle().fill(Color.red).frame(width: 11, height: 11).accessibilityHidden(true)
                        Text("Record").font(.subheadline.weight(.semibold)).foregroundStyle(theme.primaryTextColor)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Capsule().strokeBorder(Color.red, lineWidth: 1.5))
                    .padding(.vertical, 4)          // a 44-point tap area with the padding
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: "\(String(localized: "Record")). \(dataService.line(id: result.lineId)?.r ?? "")"))
                .accessibilityIdentifier(likely ? "listen.record.likely" : "listen.record")
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(theme.cardBackgroundColor))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(likely ? theme.accentColor : .clear, lineWidth: 2))
    }

    private func open(_ result: KirtanSearch.Result) {
        listener.stop()
        // The keyboard goes first, as a search result does: with it up, iOS switched the search back on
        // after the move (navigation re-review, finding 1).
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        dismiss()
        navigate(.line(result.lineId))
    }

    /// The microphone goes over to the recording as it is, with what it has just heard.
    private func record(_ result: KirtanSearch.Result) {
        recording = KirtanRecording(lineId: result.lineId, microphone: listener.handOver())
    }

    private func start() async {
        await listener.start(store: store, data: dataService, playback: playback)
    }
}
