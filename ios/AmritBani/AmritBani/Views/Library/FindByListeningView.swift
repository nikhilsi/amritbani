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

    var body: some View {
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
            .navigationTitle("Find by listening")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
        }
        .task(id: store.state) {
            // Each time the sheet opens with the model ready, a fresh listen starts.
            if store.state == .ready, listener.phase != .listening, listener.phase != .preparing { await start() }
        }
        .onDisappear { listener.stop() }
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
                Button("Download") { store.download(baseURL: dataService.audio?.baseUrl ?? "https://audio.amritbani.app/") }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accentColor)
                Button("Not now") { dismiss() }
                    .buttonStyle(.bordered)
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
            }
            if listener.phase == .listening {
                Button("Stop") { listener.stop() }
                    .buttonStyle(.bordered)
            } else {
                if listener.likely == nil {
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
            .tint(theme.accentColor)
    }

    private func row(_ result: KirtanSearch.Result, likely: Bool) -> some View {
        Button {
            listener.stop()
            dismiss()
            navigate(.line(result.lineId))
        } label: {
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
                        .font(GurmukhiFont.font(size: 20))
                        .foregroundStyle(theme.primaryTextColor)
                        .multilineTextAlignment(.leading)
                    if let under = line.lettersUnder {
                        Text(under)
                            .font(.footnote)
                            .foregroundStyle(theme.secondaryTextColor)
                            .multilineTextAlignment(.leading)
                    }
                }
                if let place = dataService.pageTitle(line: result.lineId) {
                    Text(place)
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(theme.cardBackgroundColor))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(likely ? theme.accentColor : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(likely ? .isSelected : [])
    }

    private func start() async {
        await listener.start(store: store, data: dataService, playback: playback)
    }
}
