import SwiftUI

/// A bani, top to bottom (spec 3.1, 3.2). For the four banis whose length varies by tradition, it shows
/// the length in use with a way to change it, and a one-time note the first time (spec 3.6). With a
/// recording, the player sits at the bottom: the recited line lights up, the page follows it unless
/// Follow is off, and a tap on a line plays from there (spec 3.3).
struct BaniReaderView: View {
    let baniId: Int
    let library: LibraryData
    let dataService: DataService
    let theme: AppTheme
    @Bindable var settings: AppSettings
    let playback: PlaybackService

    @State private var items: [ReaderItem] = []
    /// The first row of each line, for scrolling to the lit line.
    @State private var rowOfLine: [Int: Int] = [:]
    @AppStorage("followAlong") private var follow = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lengthVaries = false
    @State private var loadFailed = false
    @State private var showLengthPicker = false
    @AppStorage("hasSeenLengthNote") private var hasSeenLengthNote = false

    private var summary: BaniSummary? { dataService.baniSummary(id: baniId) }
    private var name: String { summary?.englishName ?? "Bani" }
    private var size: CGFloat { CGFloat(settings.scaledFontSize) }

    /// The recording for this bani at the chosen length (spec 3.6), if there is one.
    private var recording: AudioTrack? { dataService.recording(forBani: baniId, length: settings.traditionLength)?.track }
    /// This bani has recordings, just not at the chosen length.
    private var hasRecordingsElsewhere: Bool { recording == nil && (dataService.audio?.tracks.contains { $0.bani == baniId } ?? false) }
    private var isLoaded: Bool { playback.now?.baniId == baniId && playback.now?.track.track == recording?.track }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                if lengthVaries && !hasSeenLengthNote {
                    lengthNote
                }
                if loadFailed {
                    Text("This bani couldn't be read.")
                        .foregroundStyle(theme.secondaryTextColor)
                        .padding(.top, 24)
                } else if items.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
                ForEach(items) { item in
                    GurbaniLineView(item: item, library: library, settings: settings, theme: theme,
                                    lit: isLoaded && playback.litLine == item.line.id)
                        .padding(.top, item.shabadBreak ? size * 1.3 : size * 0.7)
                        .id(item.id)
                        .contentShape(Rectangle())
                        .onTapGesture { playFrom(line: item.line.id) }
                        .accessibilityAction(named: "Play from this line") { playFrom(line: item.line.id) }
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 48)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .onChange(of: playback.litLine) { _, line in
            guard follow, isLoaded, let line, let row = rowOfLine[line] else { return }
            // Reduce Motion: jump instead of gliding (spec 3.2).
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { proxy.scrollTo(row, anchor: .center) }
        }
        .onChange(of: rowOfLine) { _, rows in
            // Opening the bani: show the lit line if it's playing, else the saved place (spec 3.4).
            let line = isLoaded ? playback.litLine : playback.places.place(forBani: baniId)?.lineId
            if let line, let row = rows[line] { proxy.scrollTo(row, anchor: .center) }
        }
        }
        .safeAreaInset(edge: .bottom) {
            if let recording {
                PlayerBar(playback: playback, theme: theme, isLoaded: isLoaded, voice: recording.voice,
                          continueLine: isLoaded ? nil : continueLine,
                          onPlay: { start(resume: true) },
                          onStartOver: {
                              playback.places.clear(forBani: baniId)
                              start(resume: false)
                          },
                          follow: $follow)
            } else if hasRecordingsElsewhere {
                Text("No recording at this length")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryTextColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(theme.cardBackgroundColor.ignoresSafeArea(edges: .bottom))
            }
        }
        .background(theme.backgroundColor)
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ReaderOptionsMenu(library: library, settings: settings, lines: items.map(\.line))
            }
        }
        .task(id: settings.traditionLength) {
            let result = await dataService.readerItems(baniId: baniId, lengthIndex: settings.traditionLength.flagIndex)
            // A newer length was picked while this one loaded: its own task will fill the screen.
            guard !Task.isCancelled else { return }
            guard let result else {
                loadFailed = true
                return
            }
            items = result.items
            lengthVaries = result.lengthVaries
            var rows: [Int: Int] = [:]
            for item in result.items where rows[item.line.id] == nil { rows[item.line.id] = item.id }
            rowOfLine = rows
            #if DEBUG
            // Test aid: launch with "-ABPlay <seconds>" to start this bani's recording that far in.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-ABPlay"), i + 1 < args.count, let seconds = Double(args[i + 1]), !isLoaded {
                start(resume: false)
                playback.seek(to: seconds)
            }
            #endif
        }
        .sheet(isPresented: $showLengthPicker) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti are read at different lengths in different traditions. This sets both the text and the recording.")
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryTextColor)
                        TraditionLengthPicker(settings: settings, theme: theme)
                    }
                    .padding()
                }
                .background(theme.backgroundColor)
                .navigationTitle("Tradition length")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showLengthPicker = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    /// The saved line's Roman letters, for "Continue from".
    private var continueLine: String? {
        guard let line = playback.places.place(forBani: baniId)?.lineId else { return nil }
        return items.first { $0.line.id == line }.map { $0.line.r.isEmpty ? $0.line.g : $0.line.r }
    }

    /// Load this bani's recording and play: from the saved place (by time, or by line after a change of
    /// voice or length, spec 3.4) or from the top.
    private func start(resume: Bool, atLine line: Int? = nil) {
        guard let recording, let audio = dataService.audio else { return }
        let timing = dataService.timing(track: recording.track)
        var startAt = 0.0
        if let line {
            startAt = PlaybackLogic.start(ofLine: line, in: timing) ?? 0
        } else if resume, let place = playback.places.place(forBani: baniId) {
            startAt = PlaybackLogic.resumeTime(place: place, track: recording.track, entries: timing, lineOrder: items.map(\.line.id))
        }
        playback.load(track: recording, baseURL: audio.baseUrl, timing: timing, baniId: baniId, title: name,
                      startAt: startAt, autoplay: true)
    }

    /// Tap-to-play (spec 3.3): from this line, if the recording times it.
    private func playFrom(line: Int) {
        guard recording != nil else { return }
        if isLoaded {
            playback.playLine(line)
        } else {
            start(resume: false, atLine: line)
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text(name)
                .font(.title2.weight(.semibold))
                .foregroundStyle(theme.primaryTextColor)
            if let gurmukhi = summary?.g {
                Text(gurmukhi)
                    .font(GurmukhiFont.font(size: 22 * settings.dynamicTypeScale))
                    .foregroundStyle(theme.secondaryTextColor)
            }
            if lengthVaries {
                Button {
                    showLengthPicker = true
                } label: {
                    Text("\(settings.traditionLength.label) length · Change")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(theme.accentColor)
                }
                .padding(.top, 2)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }

    /// Shown once, the first time someone opens a bani whose length varies (spec 3.6).
    private var lengthNote: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("This is the \(settings.traditionLength.label) length. Your tradition may recite more of \(name).")
                .font(.subheadline)
                .foregroundStyle(theme.primaryTextColor)
            HStack(spacing: 20) {
                Button("Change length") {
                    hasSeenLengthNote = true
                    showLengthPicker = true
                }
                .font(.subheadline.weight(.semibold))
                Button("OK") { hasSeenLengthNote = true }
                    .font(.subheadline)
            }
            .foregroundStyle(theme.accentColor)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.cardBackgroundColor)
        .cornerRadius(10)
        .padding(.vertical, 8)
    }
}
