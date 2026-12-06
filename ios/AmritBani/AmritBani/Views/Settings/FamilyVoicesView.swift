import SwiftUI

/// Settings, Family voices (#667, docs/family-voice-spec.md): every family recording with its voice and bani.
/// Share sends the recording to family; Send to Nikhil, in TestFlight builds only (F6), sends it with a short
/// note so Nikhil can see how the timing went; Remove deletes it after asking. Words approved by Nikhil on
/// Dec 1, 2026.
struct FamilyVoicesView: View {
    let dataService: DataService
    let playback: PlaybackService
    let theme: AppTheme

    @Environment(FamilyVoiceStore.self) private var family
    @State private var removing: FamilyVoiceStore.Recording?

    private var device: String { UIDevice.current.model }

    var body: some View {
        List {
            Section {
                ForEach(family.recordings.sorted { ($0.name, $0.added) < ($1.name, $1.added) }) { r in
                    row(r)
                }
            } footer: {
                Text("Family voices stay on this \(device) and in its iCloud backup.")
                    .foregroundStyle(theme.secondaryTextColor)   // the system gray is under 4.5:1 on the light themes
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .screenTitle("Family voices", theme: theme)
        .confirmationDialog(removing.map { String(localized: "Remove \($0.name)'s recording of \(baniName($0))? It's deleted from this \(device).") } ?? "",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible, presenting: removing) { r in
            Button("Remove", role: .destructive) { remove(r) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func baniName(_ r: FamilyVoiceStore.Recording) -> String {
        dataService.baniSummary(id: r.bani)?.name ?? String(localized: "Bani")
    }

    private func row(_ r: FamilyVoiceStore.Recording) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: r.name)
                    .font(.headline)
                    .foregroundStyle(theme.primaryTextColor)
                Text(verbatim: "\(baniName(r)) · \(Self.minutes(r.duration))")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryTextColor)
            }
            Spacer(minLength: 8)
            Menu {
                if let url = family.fileURL(track: r.track) {
                    ShareLink("Share", item: url)
                    if Self.isBeta {
                        ShareLink("Send to Nikhil", item: url, message: Text(verbatim: note(r)))
                    }
                }
                Button("Remove", role: .destructive) { removing = r }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .foregroundStyle(theme.accentColor)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(Text(verbatim: "\(r.name), \(baniName(r))"))      // two of one person's recordings differ
        }
        .listRowBackground(theme.cardBackgroundColor)
    }

    private static func minutes(_ seconds: Double) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = seconds >= 3600 ? [.hour, .minute] : [.minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: seconds) ?? ""
    }

    /// The note sent with Send to Nikhil: the bani, the voice, how long, how many lines lit, the app and iOS. In
    /// English whatever the app's language, since it's for Nikhil.
    private func note(_ r: FamilyVoiceStore.Recording) -> String {
        let app = Bundle.main.infoDictionary
        let version = "\(app?["CFBundleShortVersionString"] as? String ?? "") (\(app?["CFBundleVersion"] as? String ?? ""))"
        let bani = dataService.baniSummary(id: r.bani)?.englishName ?? "bani \(r.bani)"
        return "AmritBani family voice: \(bani), \(r.name), \(Int((r.duration / 60).rounded())) min. \(r.lit) of \(r.total) lines lit. App \(version), iOS \(UIDevice.current.systemVersion)."
    }

    /// TestFlight builds, and the test build on Nikhil's phone (F6).
    static var isBeta: Bool {
        #if DEBUG
        true
        #else
        Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }

    private func remove(_ r: FamilyVoiceStore.Recording) {
        // A recording that's playing or queued in a set stops first, so the player never reads a deleted file
        // (review finding 4).
        if playback.items.contains(where: { $0.track.track == r.track }) { playback.stop() }
        family.remove(track: r.track)
    }
}
