import SwiftUI

/// Settings, Downloads (spec 3.6): keep any voice on the phone for listening without the internet. Each
/// daily-bani voice and each whole book downloads in one go, in the background and over Wi-Fi, after a
/// check that the phone has room for it.
struct DownloadsView: View {
    let dataService: DataService
    let downloads: DownloadStore
    let theme: AppTheme

    @State private var shortOfSpace: String?
    @State private var removing: Group?

    fileprivate struct Group: Identifiable {
        let id: String
        let title: String
        let detail: String
        let tracks: [AudioTrack]
        var total: Int { tracks.reduce(0) { $0 + $1.bytes } }
    }

    /// One row per daily-bani voice, the default voice first.
    private var baniGroups: [Group] {
        guard let audio = dataService.audio else { return [] }
        let byVoice = Dictionary(grouping: audio.tracks, by: \.voiceId)
        let order = byVoice.keys.sorted { ($0 == PlaybackLogic.defaultVoiceId ? 0 : 1, $0) < ($1 == PlaybackLogic.defaultVoiceId ? 0 : 1, $1) }
        return order.compactMap { id in
            guard let tracks = byVoice[id], let first = tracks.first else { return nil }
            let banis = Set(tracks.map(\.bani)).count
            return Group(id: "voice.\(id)", title: first.voice, detail: banis == 1 ? "1 bani" : "\(banis) banis", tracks: tracks)
        }
    }

    /// One row per whole book and voice.
    private var bookGroups: [Group] {
        (dataService.audio?.books ?? []).compactMap { summary in
            guard let book = dataService.bookAudio(key: summary.key) else { return nil }
            return Group(id: summary.key, title: summary.source == "G" ? "Sri Guru Granth Sahib Ji" : "Dasam Granth",
                         detail: summary.voice, tracks: book.recordings.map { AudioTrack(book: book, recording: $0) })
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(baniGroups) { row($0) }
            } header: {
                Text("Daily banis")
            }
            let books = bookGroups
            if !books.isEmpty {
                Section {
                    ForEach(books) { row($0) }
                } header: {
                    Text("Whole books")
                }
            }
            Section {
            } footer: {
                Text("Downloads here use Wi-Fi and carry on with the app closed. Free on this iPhone: \(size(DownloadStore.freeBytes)).")
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .navigationTitle("Downloads")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Not enough space", isPresented: Binding(get: { shortOfSpace != nil }, set: { if !$0 { shortOfSpace = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shortOfSpace ?? "")
        }
        .confirmationDialog(removing.map { "Remove \($0.title), \($0.detail), from this iPhone?" } ?? "",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let removing { downloads.removeAll(removing.tracks) }
            }
        } message: {
            Text("It plays from the internet again, and can be downloaded again here.")
        }
        #if DEBUG
        .task {
            // Test aid: launch with "-ABDownload <row id>" (a book's key, or voice.<id>) to start that download.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-ABDownload"), i + 1 < args.count,
               let g = (baniGroups + bookGroups).first(where: { $0.id == args[i + 1] }) {
                start(g, stored: downloads.bytesStored(g.tracks))
            }
        }
        #endif
    }

    private func row(_ g: Group) -> some View {
        _ = downloads.changes                       // refresh as files land
        let stored = downloads.bytesStored(g.tracks)
        let waiting = g.tracks.contains { downloads.queued.contains($0.track) }
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(g.title)
                    .font(.headline)
                    .foregroundStyle(theme.primaryTextColor)
                Text("\(g.detail) · \(size(Int64(g.total)))")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryTextColor)
                if waiting {
                    Text("Downloading: \(size(Int64(stored))) of \(size(Int64(g.total)))")
                        .font(.caption)
                        .foregroundStyle(theme.accentColor)
                } else if stored == g.total {
                    Text("On this iPhone")
                        .font(.caption)
                        .foregroundStyle(theme.accentColor)
                } else if stored > 0 {
                    Text("\(size(Int64(stored))) of \(size(Int64(g.total))) on this iPhone")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                }
            }
            Spacer(minLength: 8)
            if waiting {
                Button("Stop") { downloads.stopAll(g.tracks) }
                    .buttonStyle(.borderless)
            } else {
                if stored < g.total {
                    Button("Download") { start(g, stored: stored) }
                        .buttonStyle(.borderless)
                }
                if stored > 0 {
                    Button("Remove") { removing = g }
                        .buttonStyle(.borderless)
                        .foregroundStyle(theme.secondaryTextColor)
                }
            }
        }
        .font(.subheadline.weight(.medium))
        .tint(theme.accentColor)
        .listRowBackground(theme.cardBackgroundColor)
    }

    /// The free-space check, then the download (spec 3.6). Leaves 300 MB spare for the phone.
    private func start(_ g: Group, stored: Int) {
        guard let audio = dataService.audio else { return }
        let needed = Int64(g.total - stored), free = DownloadStore.freeBytes
        guard free >= needed + 300_000_000 else {
            shortOfSpace = "\(g.title), \(g.detail), needs \(size(needed)), and this iPhone has \(size(free)) free."
            return
        }
        downloads.downloadAll(g.tracks, baseURL: audio.baseUrl)
    }

    private func size(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
