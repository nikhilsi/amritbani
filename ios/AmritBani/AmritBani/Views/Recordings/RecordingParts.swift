import SwiftUI

/// Words about a recording, the same wherever one is shown.
enum RecordingWords {
    /// "6 min", or "45 sec" for a short one.
    static func length(_ seconds: Double) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = seconds >= 3600 ? [.hour, .minute] : seconds >= 60 ? [.minute] : [.second]
        formatter.unitsStyle = .short
        return formatter.string(from: seconds) ?? ""
    }

    /// What there is to say about its lines, or nil.
    static func status(_ r: FamilyVoiceStore.Recording, model: KirtanModelStore.State) -> String? {
        if r.isPending { return model == .ready ? String(localized: "Getting the lines ready") : nil }
        if let share = r.litShare, share < 0.5 { return String(localized: "Some lines won't light up. The whole recording plays.") }
        return nil
    }
}

/// A recording on its shabad's page (#804): play, the name, how long it is, and its menu.
struct RecordingCard: View {
    let recording: FamilyVoiceStore.Recording
    let dataService: DataService
    let playback: PlaybackService
    let settings: AppSettings
    let theme: AppTheme
    @Environment(KirtanModelStore.self) private var model
    @Environment(\.navigateTo) private var navigateTo

    var body: some View {
        HStack(spacing: 4) {
            Button { navigateTo(.recording(recording.track, play: true)) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "play.circle.fill")
                        .font(.title)
                        .foregroundStyle(theme.accentColor)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: recording.name)
                            .font(.headline)
                            .foregroundStyle(theme.primaryTextColor)
                        Text(verbatim: RecordingWords.length(recording.duration))
                            .font(.footnote)
                            .foregroundStyle(theme.secondaryTextColor)
                        if let status = RecordingWords.status(recording, model: model.state) {
                            Text(status)
                                .font(.footnote)
                                .foregroundStyle(theme.secondaryTextColor)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: [String(localized: "Play"), recording.name, RecordingWords.length(recording.duration),
                                                RecordingWords.status(recording, model: model.state)].compactMap { $0 }.joined(separator: ". ")))
            .accessibilityIdentifier("recording.card")
            RecordingMenu(recording: recording, dataService: dataService, playback: playback, settings: settings, theme: theme)
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 12).fill(theme.cardBackgroundColor))
    }
}

/// Rename, Share and Remove, on every recording wherever it's shown. TestFlight builds also have Send to Nikhil
/// (family-voice-spec F6), with a short note on how the timing went.
struct RecordingMenu: View {
    let recording: FamilyVoiceStore.Recording
    let dataService: DataService
    let playback: PlaybackService
    let settings: AppSettings
    let theme: AppTheme

    @Environment(FamilyVoiceStore.self) private var family
    @State private var renaming = false
    @State private var name = ""
    @State private var removing = false
    @State private var sharing: SharedFile?

    struct SharedFile: Identifiable {
        let id = UUID()
        let items: [Any]
    }

    var body: some View {
        Menu {
            Button { name = recording.name; renaming = true } label: { Label("Rename", systemImage: "pencil") }
            Button { share(note: nil) } label: { Label("Share", systemImage: "square.and.arrow.up") }
            if Self.isBeta {
                Button { share(note: note) } label: { Label("Send to Nikhil", systemImage: "paperplane") }
            }
            Button(role: .destructive) { removing = true } label: { Label("Remove", systemImage: "trash") }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
                .foregroundStyle(theme.accentColor)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(verbatim: "\(recording.name), \(dataService.title(of: recording))"))
        .accessibilityIdentifier("recording.menu")
        .alert("Rename", isPresented: $renaming) {
            TextField("Name", text: $name)
            Button("Save") { rename() }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Remove this recording? It's deleted from this \(UIDevice.current.model).", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { remove() }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(item: $sharing) { ActivitySheet(items: $0.items) }
    }

    private func rename() {
        let before = recording.voiceId
        family.rename(track: recording.track, to: name)
        // A bani that played in this voice still does, under the number the new name gave it.
        if recording.shabad == nil, let after = family.recording(track: recording.track)?.voiceId, after != before,
           settings.preferredVoices[String(recording.bani)] == before {
            settings.preferredVoices[String(recording.bani)] = after
        }
    }

    private func share(note: String?) {
        guard let file = family.sharedFile(track: recording.track, title: dataService.title(of: recording)) else { return }
        sharing = SharedFile(items: [file] + (note.map { [$0] } ?? []))
    }

    /// The note sent with Send to Nikhil. In English whatever the app's language, since it's for Nikhil.
    private var note: String {
        let app = Bundle.main.infoDictionary
        let version = "\(app?["CFBundleShortVersionString"] as? String ?? "") (\(app?["CFBundleVersion"] as? String ?? ""))"
        let of = recording.shabad.map { "shabad \($0.source)\($0.number)" } ?? dataService.baniSummary(id: recording.bani)?.englishName ?? "bani \(recording.bani)"
        let share = recording.litShare.map { ", lit \(Int($0 * 100))% of the time" } ?? ""
        return "AmritBani recording: \(of), \(recording.name), \(Int((recording.duration / 60).rounded())) min. \(recording.lit) of \(recording.total) lines lit\(share). App \(version), iOS \(UIDevice.current.systemVersion)."
    }

    private func remove() {
        // A recording that's playing or queued in a set stops first, so the player never reads a deleted file
        // (family voices review, finding 4).
        if playback.items.contains(where: { $0.track.track == recording.track }) { playback.stop() }
        family.remove(track: recording.track)
    }

    /// TestFlight builds, and the test build on Nikhil's phone (F6).
    static var isBeta: Bool {
        #if DEBUG
        true
        #else
        Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }
}

/// iOS's share sheet for a file.
private struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

extension DataService {
    /// What a recording is of: the bani's name, or the shabad's line it was recorded from.
    func title(of r: FamilyVoiceStore.Recording) -> String {
        guard let shabad = r.shabad else { return baniSummary(id: r.bani)?.name ?? String(localized: "Bani") }
        return line(id: shabad.line).map { ReaderLogic.keepingDandasAttached($0.shortText) } ?? String(localized: "Shabad")
    }

    /// Where a recording is, for a list: "Ang 201". Nil for a bani's.
    func place(of r: FamilyVoiceStore.Recording) -> String? { r.shabad.flatMap { pageTitle(line: $0.line) } }
}
