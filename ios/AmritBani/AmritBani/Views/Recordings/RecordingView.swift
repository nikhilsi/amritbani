import SwiftUI

/// A recording of a shabad, on a screen of its own (#804): all the shabad's lines together, the player at the bottom,
/// the line and word being sung lit. Not on the ang: one shabad in five runs over two angs, and kirtan goes back to
/// the rahao after every verse, so the page would turn back and forth (Nikhil, Dec 31, 2026).
struct RecordingView: View {
    let track: Int
    /// Plays as it opens, from a card or the list. Not right after recording, with the kirtan still going on.
    let autoplay: Bool
    let library: LibraryData
    let dataService: DataService
    let theme: AppTheme
    @Bindable var settings: AppSettings
    let playback: PlaybackService

    @Environment(FamilyVoiceStore.self) private var family
    @Environment(KirtanModelStore.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @AppStorage("followAlong") private var follow = true
    @State private var opened = false
    @State private var showOptions = false
    @State private var sharing: ShareItem?
    @State private var awake = UUID()

    private var recording: FamilyVoiceStore.Recording? { family.recording(track: track) }
    private var items: [ReaderItem] {
        recording?.shabad.flatMap { dataService.shabad(containing: $0.line) }.map { ReaderLogic.items($0.lines) } ?? []
    }
    private var size: CGFloat { CGFloat(settings.scaledFontSize) }
    private var isLoaded: Bool { playback.now?.track.track == track }
    private var keepAwake: Bool { isLoaded && playback.isPlaying }

    var body: some View {
        Group {
            if let recording { screen(recording) } else { Color.clear }
        }
        .background(theme.backgroundColor)
        .screenTitle(recording.flatMap { dataService.place(of: $0) } ?? "", theme: theme)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .appToolbar(gear: .options { showOptions = true })
        .onChange(of: recording == nil) { if recording == nil { dismiss() } }       // removed from its menu
        .onAppear {
            ScreenAwake.set(keepAwake, for: awake)
            guard !opened else { return }
            opened = true
            if autoplay, !(isLoaded && playback.isPlaying) { play(at: 0) }
            #if DEBUG
            // Test aid: launch with "-ABPlay <seconds>" to play from there.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-ABPlay"), i + 1 < args.count, let at = Double(args[i + 1]) { play(at: at) }
            #endif
        }
        .onChange(of: keepAwake) { _, on in ScreenAwake.set(on, for: awake) }
        .onDisappear { ScreenAwake.set(false, for: awake) }
        .sheet(item: $sharing) { ShareSheet(item: $0) }
        .sheet(isPresented: $showOptions) {
            ReadingOptionsSheet(library: library, settings: settings, options: ReadingOptions(lines: items.map(\.line)), theme: theme)
        }
    }

    private func screen(_ r: FamilyVoiceStore.Recording) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    header(r)
                    ForEach(items) { item in
                        let lit = follow && isLoaded && playback.litRow == item.id
                        GurbaniLineView(item: item, library: library, settings: settings, theme: theme, lit: lit, playback: lit ? playback : nil)
                            .padding(.top, size * 0.7)
                            .id(item.id)
                            .contentShape(Rectangle())
                            .onTapGesture { playFrom(item.id) }
                            .modifier(LineMenu(line: item.line, place: place(item.line), library: library, settings: settings, theme: theme,
                                               onPlay: r.isTimed ? { playFrom(item.id) } : nil, sharing: $sharing))
                            .accessibilityActions { if r.isTimed { Button("Play from this line") { playFrom(item.id) } } }
                    }
                    if let shabad = r.shabad, let where_ = dataService.index?.locate(shabad.line) {
                        NavigationLink(value: Route.line(shabad.line)) {
                            Label(where_.source == "G" ? String(localized: "Open Ang \(String(where_.page))") : String(localized: "Open page \(String(where_.page))"), systemImage: "book")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(theme.accentColor)
                                .frame(minHeight: 44)
                        }
                        .padding(.top, 24)
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: playback.playingRow) { _, row in
                guard follow, isLoaded, let row, playback.litRow != nil else { return }     // dark: the page stays
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { proxy.scrollTo(row, anchor: .center) }
            }
            .onChange(of: follow) { _, on in
                guard on, isLoaded, let row = playback.litRow else { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { proxy.scrollTo(row, anchor: .center) }
            }
        }
        .safeAreaInset(edge: .bottom) {
            PlayerBar(playback: playback, theme: theme, isLoaded: isLoaded, voice: r.name, voices: [], onChooseVoice: { _ in },
                      fallbackNote: nil, continueLine: nil, onPlay: { play(at: 0) }, onStartOver: { play(at: 0) },
                      timed: r.isTimed, follow: $follow)
        }
    }

    private func header(_ r: FamilyVoiceStore.Recording) -> some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 4) {
                Color.clear.frame(width: 44, height: 1)                 // balances the menu, so the name is centered
                VStack(spacing: 4) {
                    Text(verbatim: r.name)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(theme.primaryTextColor)
                    Text(verbatim: RecordingWords.length(r.duration))
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryTextColor)
                    if let status = RecordingWords.status(r, model: model.state) {
                        Text(status)
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryTextColor)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                RecordingMenu(recording: r, dataService: dataService, playback: playback, settings: settings, theme: theme)
            }
            if r.isPending, model.state != .ready {
                LinesDownload(dataService: dataService, theme: theme)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 12).fill(theme.cardBackgroundColor))
            }
        }
        .padding(.top, 16)
        .padding(.bottom, 8)
    }

    /// Where a line is, on a shared card, as its page says it.
    private func place(_ line: Line) -> String {
        guard let place = dataService.index?.locate(line.id) else { return "" }
        return place.source == "G" ? String(localized: "Sri Guru Granth Sahib Ji, Ang \(String(place.page))") : String(localized: "Dasam Granth, page \(String(place.page))")
    }

    private func play(at seconds: Double) {
        guard let recording else { return }
        playback.load(track: family.audioTrack(recording), baseURL: "", timing: dataService.timing(track: track), baniId: 0,
                      title: dataService.title(of: recording), startAt: seconds, autoplay: true)
    }

    /// A tapped line plays from the first place it's sung.
    private func playFrom(_ row: Int) {
        guard recording?.isTimed == true else { return }
        if isLoaded {
            playback.playRow(row)
        } else if let at = PlaybackLogic.startTime(fromRow: row, in: dataService.timing(track: track)) {
            play(at: at)
        }
    }
}
