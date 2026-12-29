import SwiftUI

/// Settings, Downloads (spec 3.6): keep any voice on the phone for listening without the internet. Each
/// daily-bani voice and each whole book downloads in one go, in the background and over Wi-Fi, after a
/// check that the phone has room for it.
struct DownloadsView: View {
    let dataService: DataService
    let downloads: DownloadStore
    let theme: AppTheme

    @State private var shortOfSpace: String?
    /// "iPhone" or "iPad", so the words fit the device (breaker finding 12).
    private var device: String { UIDevice.current.model }
    @State private var removing: Group?
    /// Built once when the screen opens: a whole book is 1,430 recordings (downloads review, finding 4).
    @State private var banis: [Group] = []
    @State private var books: [Group] = []
    @State private var free: Int64 = 0
    @State private var freeCheckedAt = Date.distantPast
    /// Find by listening's kirtan model (#689): 128 MB, downloaded once.
    @Environment(KirtanModelStore.self) private var kirtanModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var removingModel = false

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
            return Group(id: "voice.\(id)", title: localizedName(first.voice), detail: String(localized: "\(banis) banis"), tracks: tracks)
        }
    }

    /// One row per whole book and voice.
    private var bookGroups: [Group] {
        (dataService.audio?.books ?? []).compactMap { summary in
            guard let book = dataService.bookAudio(key: summary.key) else { return nil }
            return Group(id: summary.key, title: summary.source == "G" ? String(localized: "Sri Guru Granth Sahib Ji") : String(localized: "Dasam Granth"),
                         detail: localizedName(summary.voice), tracks: book.recordings.map { AudioTrack(book: book, recording: $0) })
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(banis) { row($0) }
            } header: {
                Text("Daily banis").foregroundStyle(theme.secondaryTextColor)
            }
            if !books.isEmpty {
                Section {
                    ForEach(books) { row($0) }
                } header: {
                    Text("Whole books").foregroundStyle(theme.secondaryTextColor)
                }
            }
            Section {
                modelRow
            } header: {
                Text("Find by listening").foregroundStyle(theme.secondaryTextColor)
            }
            Section {
            } footer: {
                Text(String(localized: "Downloads wait for Wi-Fi. They keep going when the \(device) is locked. Free space on this \(device): \(size(free))."))
                    .foregroundStyle(theme.secondaryTextColor)   // the system gray is under 4.5:1 on the light themes
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .screenTitle("Downloads", theme: theme)
        .alert("Not enough space", isPresented: Binding(get: { shortOfSpace != nil }, set: { if !$0 { shortOfSpace = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shortOfSpace ?? "")
        }
        .confirmationDialog(removing.map { "Remove \($0.title) (\($0.detail)) from this \(device)?" } ?? "",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let removing { downloads.removeAll(removing.tracks) }
            }
        } message: {
            Text("It will play from the internet again. You can download it here again.")
        }
        .task {
            banis = baniGroups
            books = bookGroups
            free = DownloadStore.freeBytes
            downloads.refreshQueued()
            #if DEBUG
            // Test aid: launch with "-ABRemove <row id>" to remove that row's downloads.
            if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-ABRemove"), i + 1 < ProcessInfo.processInfo.arguments.count,
               let g = (banis + books).first(where: { $0.id == ProcessInfo.processInfo.arguments[i + 1] }) {
                downloads.removeAll(g.tracks)
            }
            // Test aid: launch with "-ABDownload <row id>" (a book's key, or voice.<id>) to start that download.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-ABDownload"), i + 1 < args.count,
               let g = (banis + books).first(where: { $0.id == args[i + 1] }) {
                start(g, stored: downloads.bytesStored(g.tracks))
                // And "-ABStopAfter <seconds>" to tap Stop that long after, writing the moment to
                // Application Support/ab-stop.txt (phone test round 8).
                if let j = args.firstIndex(of: "-ABStopAfter"), j + 1 < args.count, let secs = Double(args[j + 1]) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + secs) {
                        downloads.stopAll(g.tracks)
                        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("ab-stop.txt")
                        try? "\(Date().timeIntervalSince1970)".write(to: url, atomically: true, encoding: .utf8)
                    }
                }
            }
            #endif
        }
        .confirmationDialog("Remove \(String(localized: "Find by listening")) (\(modelSize)) from this \(device)?",
                            isPresented: $removingModel, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { kirtanModel.remove() }
        }
        .onChange(of: downloads.changes) { _, _ in
            // Free space, at most every few seconds while files land.
            guard Date().timeIntervalSince(freeCheckedAt) > 5 else { return }
            free = DownloadStore.freeBytes
            freeCheckedAt = Date()
        }
    }

    private func row(_ g: Group) -> some View {
        _ = downloads.changes                       // refresh as files land
        let stored = downloads.bytesStored(g.tracks)
        let waiting = g.tracks.contains { downloads.queued.contains($0.track) }
        // Given up on after every try, and not kept since by playing them.
        let missed = waiting ? 0 : g.tracks.filter { downloads.failed.contains($0.track) && downloads.localURL(for: $0) == nil }.count
        if !waiting { downloads.forgetShown(row: g.id) }
        return rowLayout {
            VStack(alignment: .leading, spacing: 2) {
                Text(g.title)
                    .font(.headline)
                    .foregroundStyle(theme.primaryTextColor)
                Text("\(g.detail) · \(size(Int64(g.total)))")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryTextColor)
                if waiting {
                    // On cellular or a hotspot, queued downloads wait for Wi-Fi (downloads review, finding 7).
                    DownloadingLine(downloads: downloads, row: g.id, tracks: g.tracks, total: g.total, theme: theme)
                } else if stored == g.total {
                    Text("On this \(device)")
                        .font(.caption)
                        .foregroundStyle(theme.accentColor)
                } else if stored > 0 {
                    Text(String(localized: "\(size(Int64(stored))) of \(size(Int64(g.total))) on this \(device)"))
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                if missed > 0 {
                    Text("\(missed) recordings didn't download. Tap Download to try again.")
                        .font(.caption)
                        .foregroundStyle(theme.primaryTextColor)
                        .accessibilityIdentifier("downloads.missed.\(g.id)")
                }
            }
            if !stacked { Spacer(minLength: 8) }
            if waiting {
                rowButton("Stop") { downloads.stopAll(g.tracks) }
            } else {
                if stored < g.total {
                    rowButton("Download") { start(g, stored: stored) }
                }
                if stored > 0 {
                    rowButton("Remove") { removing = g }
                        .foregroundStyle(theme.secondaryTextColor)
                }
            }
        }
        .font(.subheadline.weight(.medium))
        .tint(theme.accentColor)
        .listRowBackground(theme.cardBackgroundColor)
    }

    /// The model's size as every other text gives it, 128 MB: it's 128.98, which the formatter rounds to 129.
    private var modelSize: String { size(Int64(KirtanModelStore.downloadBytes) / 1_000_000 * 1_000_000) }

    /// The kirtan model's row (#689), in the same words as the recordings' rows.
    private var modelRow: some View {
        let total = Int64(KirtanModelStore.downloadBytes) / 1_000_000 * 1_000_000
        return rowLayout {
            VStack(alignment: .leading, spacing: 2) {
                Text("Find by listening")
                    .font(.headline)
                    .foregroundStyle(theme.primaryTextColor)
                Text(modelSize)
                    .font(.caption)
                    .foregroundStyle(theme.secondaryTextColor)
                switch kirtanModel.state {
                case .downloading(let share, let waiting):
                    let done = Int64(share * Double(total))
                    Text(waiting ? String(localized: "Waiting for Wi-Fi: \(size(done)) of \(modelSize)")
                                 : String(localized: "Downloading: \(size(done)) of \(modelSize)"))
                        .font(.caption)
                        .foregroundStyle(waiting ? theme.secondaryTextColor : theme.accentColor)
                case .ready:
                    Text("On this \(device)")
                        .font(.caption)
                        .foregroundStyle(theme.accentColor)
                default:
                    EmptyView()
                }
            }
            if !stacked { Spacer(minLength: 8) }
            switch kirtanModel.state {
            case .downloading, .compiling:
                rowButton("Stop") { kirtanModel.cancel() }
            case .ready:
                rowButton("Remove") { removingModel = true }
                    .foregroundStyle(theme.secondaryTextColor)
            default:
                rowButton("Download") {
                    if let message = KirtanModelStore.shortOfSpace {
                        shortOfSpace = message
                    } else {
                        kirtanModel.download(baseURL: dataService.audio?.baseUrl ?? "https://audio.amritbani.app/")
                    }
                }
            }
        }
        .font(.subheadline.weight(.medium))
        .tint(theme.accentColor)
        .listRowBackground(theme.cardBackgroundColor)
    }

    /// A row: the words, then its buttons beside them, or under them from the largest standard text size up,
    /// where side by side broke words mid-word ("Down-load", "Rajinder-pal"; found in ShirdiVani's copy and the
    /// sweep, Dec 5).
    private var stacked: Bool { typeSize >= .xxxLarge }

    private var rowLayout: AnyLayout {
        stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
    }

    /// A row's text button with a full-size tap area: at least 44 points (the sweep found 19, #714).
    private func rowButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }

    /// The free-space check, then the download (spec 3.6). Counts what's already queued, and leaves
    /// 300 MB spare for the phone (downloads review, finding 8).
    private func start(_ g: Group, stored: Int) {
        guard let audio = dataService.audio else { return }
        let needed = Int64(g.total - stored)
        let room = DownloadStore.freeBytes - Int64(downloads.queuedBytes) - 300_000_000
        guard room >= needed else {
            shortOfSpace = String(localized: "\(g.title) (\(g.detail)) needs \(size(needed)). There's room for \(size(max(0, room))). That counts what's already downloading. It also leaves 300 MB free for the \(device).")
            return
        }
        downloads.downloadAll(g.tracks, baseURL: audio.baseUrl)
    }

    private func size(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

/// A row's progress while it downloads, counting what has arrived of files still on the way. Its own view, so
/// the bytes arriving redraw this one line and not the list.
private struct DownloadingLine: View {
    let downloads: DownloadStore
    let row: String
    let tracks: [AudioTrack]
    let total: Int
    let theme: AppTheme

    var body: some View {
        _ = downloads.progressTick
        _ = downloads.changes
        let done = ByteCountFormatter.string(fromByteCount: Int64(downloads.bytesShown(tracks, row: row)), countStyle: .file)
        let all = ByteCountFormatter.string(fromByteCount: Int64(total), countStyle: .file)
        return Text(downloads.onWiFi ? String(localized: "Downloading: \(done) of \(all)") : String(localized: "Waiting for Wi-Fi: \(done) of \(all)"))
            .font(.caption)
            .foregroundStyle(downloads.onWiFi ? theme.accentColor : theme.secondaryTextColor)
            .accessibilityIdentifier("downloads.progress.\(row)")
    }
}
