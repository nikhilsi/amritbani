import SwiftUI

/// One ang of Sri Guru Granth Sahib Ji or one page of the Dasam Granth (spec 3.1, 3.2).
/// Swipe sideways or use the buttons at the bottom to turn the page.
///
/// With the book's audio, the player sits at the bottom (spec 3.3, step 8). Play plays the whole book
/// from this page, on through the pages after it; a tap on a line plays from that line. The recited
/// line lights up, and the page turns with the recitation unless Follow is off. The book remembers its
/// place, one place per book whatever the voice (spec 3.4).
struct PageReaderView: View {
    let source: String
    let library: LibraryData
    let dataService: DataService
    let theme: AppTheme
    @Bindable var settings: AppSettings
    let playback: PlaybackService

    @State private var number: Int
    /// A line to show when the page opens (from search or favorites).
    let focusLine: Int?
    @AppStorage("followAlong") private var follow = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var awakeHolder = UUID()
    @State private var sharing: ShareItem?
    @State private var showOptions = false
    /// Recording a shabad (#804), from the line held.
    @State private var recordingFrom: RecordingLine?
    @Environment(FamilyVoiceStore.self) private var family

    private struct RecordingLine: Identifiable { let id: Int }
    /// The page has been shown: it scrolls to the line it was opened at once, not again on the way back from
    /// another screen.
    @State private var hasAppeared = false
    /// The book is paused on another page, and the reader turned to this one or opened it: Play starts here.
    @State private var leftPlace = false
    /// Opened at a line (search, favorites, the Hukamnama): the line is marked, and Follow holds still
    /// until you play or tap, so a book playing elsewhere doesn't pull the page away (review, finding 15).
    @State private var holdFollow = false
    /// Play from a page whose first line is dark starts a line early, on the page before. Follow doesn't
    /// turn back to that page; it waits until the recitation reaches this one (breaker finding 4).
    @State private var earliestPage: Int?
    @State private var lineNote: String?
    @State private var lineNoteTask: Task<Void, Never>?
    /// The row playing when the early-start hold began: moving back past it ends the hold.
    @State private var earlyStartRow: Int?

    init(source: String, start: Int, library: LibraryData, dataService: DataService, theme: AppTheme,
         settings: AppSettings, playback: PlaybackService, focusLine: Int? = nil) {
        self.focusLine = focusLine
        _holdFollow = State(initialValue: focusLine != nil)
        self.source = source
        self.library = library
        self.dataService = dataService
        self.theme = theme
        self.settings = settings
        self.playback = playback
        _number = State(initialValue: start)
    }

    private var lastPage: Int { ReaderLogic.pageCount[source] ?? 1 }
    private var isGranth: Bool { source == "G" }
    private var size: CGFloat { CGFloat(settings.scaledFontSize) }
    private var items: [ReaderItem] { ReaderLogic.items(dataService.page(source: source, number: number)?.lines ?? []) }

    /// Raag names on this ang, or the Dasam Granth composition this page belongs to.
    private var context: String {
        if isGranth {
            return ReaderLogic.raags(forAng: number, in: library.raags).map(\.name).filter { !$0.isEmpty }.joined(separator: " · ")
        }
        return ReaderLogic.composition(forPage: number, in: library.dasamCompositions)?.displayName ?? ""
    }

    private var title: String { isGranth ? String(localized: "Ang \(String(number))") : String(localized: "Page \(String(number))") }
    private var bookName: String { isGranth ? String(localized: "Sri Guru Granth Sahib Ji") : String(localized: "Dasam Granth") }

    // MARK: The book's audio

    /// One place and one voice choice per book (spec 3.4, 3.6).
    private var bookKey: String { PlaybackLogic.bookKey(source: source) }
    private var book: BookAudio? { dataService.bookAudio(source: source, voiceId: settings.preferredVoices[bookKey]) }
    private var voices: [VoiceChoice] { dataService.bookVoices(source: source).map { VoiceChoice(id: $0.voiceId, name: $0.voice) } }
    /// This book is the one in the player, in the voice chosen now.
    private var isLoaded: Bool { playback.setKey == bookKey && playback.now?.track.voiceId == book?.voiceId }
    private var otherPlaying: Bool { playback.isPlaying && !isLoaded }
    /// The line the recitation is on: before a recording's first line, that one; once the book has ended, its last.
    private var currentLine: Int? {
        playback.startsOver ? playback.entries.last?.lineId : playback.playingLineId ?? playback.entries.first?.lineId
    }
    /// The page the recitation is on, in this book.
    private var playingPage: Int? {
        guard let id = currentLine, let place = dataService.index?.locate(id),
              place.source == source else { return nil }
        return place.page
    }
    /// Play carries on with what's loaded, unless the reader has gone to another page since it was paused: then
    /// Play starts from the page being read, as Help says, and the bar offers what it does before the first Play.
    /// Going by what the reader did, not by which page the line is on: with Follow off the recitation moves on
    /// while the page stays, and Pause then Play carries on there (review, finding 1).
    private var resumesHere: Bool { isLoaded && (playback.isPlaying || !leftPlace) }
    /// The reader came to this page: is the book paused on another one? Its place is saved then, so "Continue from"
    /// on the page it's on names the line Play goes to, a slider moved while paused included.
    /// A page opened after the book has ended plays from there, its last page too.
    private func updateLeftPlace(opened: Bool = false) {
        leftPlace = isLoaded && !playback.isPlaying && (playingPage != number || (opened && playback.startsOver))
        if leftPlace { playback.saveNow() }
    }
    /// Keep the screen awake while reading along (spec 3.3).
    private var keepAwake: Bool { isLoaded && playback.isPlaying }
    private var savedPlace: Place? { playback.places.place(forSet: bookKey)?.place }
    /// The saved line, when it's on this page: Play picks up there instead of at the top of the page.
    private var savedLineHere: Line? {
        guard let id = savedPlace?.lineId else { return nil }
        return items.first { $0.line.id == id }?.line
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    VStack(spacing: 4) {
                        Text(bookName)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(theme.accentColor)
                        Text(title)
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(theme.primaryTextColor)
                        if !context.isEmpty {
                            Text(context)
                                .font(.subheadline)
                                .foregroundStyle(theme.secondaryTextColor)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
                    .id("top")

                    ForEach(items) { item in
                        // A shabad's recordings, above its first line on this page (#804).
                        ForEach(cards(above: item)) { r in
                            RecordingCard(recording: r, dataService: dataService, playback: playback, settings: settings, theme: theme)
                                .padding(.top, size * 0.9)
                        }
                        // Follow off turns off the highlight too, not only the page moving (Nikhil, Dec 5, #712).
                        let lit = follow && isLoaded && playback.litLineId == item.line.id
                        GurbaniLineView(item: item, library: library, settings: settings, theme: theme,
                                        lit: lit,
                                        marked: (follow && isLoaded && playback.litLineId == nil && playback.playingLineId == item.line.id)
                                            || (holdFollow && item.line.id == focusLine),
                                        playback: lit ? playback : nil)
                            .padding(.top, item.shabadBreak ? size * 1.3 : size * 0.7)
                            .id(lineAnchor(item.line.id))
                            .contentShape(Rectangle())
                            .onTapGesture { playFrom(item) }
                            .modifier(LineMenu(line: item.line, place: isGranth ? String(localized: "Sri Guru Granth Sahib Ji, Ang \(String(number))") : String(localized: "Dasam Granth, page \(String(number))"),
                                               library: library, settings: settings,
                                               theme: theme, onPlay: book == nil ? nil : { playFrom(item) }, sharing: $sharing,
                                               onRecord: { recordingFrom = RecordingLine(id: item.line.id) }))
                            .accessibilityActions {
                                Button("Record this shabad") { recordingFrom = RecordingLine(id: item.line.id) }
                                if book != nil {
                                    Button("Play from this line") { playFrom(item) }
                                }
                            }
                    }

                    pageButtons
                        .padding(.top, 36)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .onAppear {
                // Opened, or back from another page that started the book since: the paath may be paused elsewhere.
                // Back from Settings, nothing has changed (second review, finding 1).
                if !hasAppeared || playback.startedBy != awakeHolder { updateLeftPlace(opened: !hasAppeared) }
                guard !hasAppeared else { return }
                hasAppeared = true
                guard let focusLine else { return }
                DispatchQueue.main.async { proxy.scrollTo(lineAnchor(focusLine), anchor: .center) }
            }
            .onChange(of: number) { _, _ in
                if leftPlace, playingPage == number { leftPlace = false }        // back on the paath's page
                // A new page: show the recited line when the page turned with the recitation, else the top.
                if follow, !holdFollow, isLoaded, let id = playback.playingLineId, items.contains(where: { $0.line.id == id }) {
                    proxy.scrollTo(lineAnchor(id), anchor: .center)
                } else {
                    proxy.scrollTo("top", anchor: .top)
                }
            }
            .onChange(of: follow) { _, on in
                // Turning Follow back on goes straight to the line being recited, turning the page if it's on
                // another one (#712). It also ends a hold on a line opened from search.
                // Before the recording's first line, its first line, as the jumps handler does (#712 review,
                // finding 2).
                guard on, isLoaded, let id = currentLine else { return }
                holdFollow = false
                if let place = dataService.index?.locate(id), place.source == source, place.page != number {
                    // Started a line early from this page: stay until the recitation reaches it (finding 3).
                    if let earliest = earliestPage, place.page < earliest { return }
                    number = place.page
                } else {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { proxy.scrollTo(lineAnchor(id), anchor: .center) }
                }
            }
            .onChange(of: playback.playingLineId) { _, id in
                if leftPlace, playingPage == number { leftPlace = false }        // moved here from the lock screen
                // The line playing, lit or not: a dark line keeps the shabad in view (spec 3.3).
                // Not at the end of the book, when the clock goes back to 0:00 of its last recording.
                guard follow, !holdFollow, isLoaded, !playback.startsOver, let id else { return }
                let place = dataService.index?.locate(id)
                if let earliest = earliestPage, let page = place?.page {
                    // Hold only while the recitation moves on from where it started. Moving it back (a tap,
                    // the slider, Previous, the lock screen) ends the hold (fixes review finding 1).
                    let row = playback.playingRow ?? 0
                    if page < earliest && row >= (earlyStartRow ?? row) {
                        earlyStartRow = earlyStartRow ?? row
                        return
                    }
                    earliestPage = nil
                    earlyStartRow = nil
                }
                if let place, place.source == source, place.page != number {
                    number = place.page         // turn the page with the recitation
                } else {
                    // Reduce Motion: jump instead of gliding (spec 3.2).
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { proxy.scrollTo(lineAnchor(id), anchor: .center) }
                }
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 40)
                .onEnded { value in
                    let dx = value.translation.width, dy = value.translation.height
                    guard abs(dx) > 80, abs(dx) > abs(dy) * 1.5 else { return }
                    turn(dx < 0 ? 1 : -1)
                }
        )
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                if otherPlaying {
                    PlayingElsewhereStrip(playback: playback, theme: theme)
                }
                if let lineNote {
                    Text(lineNote)
                        .font(.footnote)
                        .foregroundStyle(theme.primaryTextColor)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(theme.cardBackgroundColor)
                }
                if let book {
                    PlayerBar(playback: playback, theme: theme, isLoaded: resumesHere, voice: book.voice,
                              voices: voices, onChooseVoice: { settings.preferredVoices[bookKey] = $0 },
                              fallbackNote: nil,
                              continueLine: resumesHere ? nil : savedLineHere.map(\.shortText),
                              onPlay: { start(savedLineHere != nil ? .resume : .page) },
                              onResume: {
                                  holdFollow = false
                                  playback.startedBy = awakeHolder
                              },      // playing ends the hold on a line opened from search
                              onStartOver: { start(.page) },
                              startOverLabel: isGranth ? String(localized: "Top of the ang") : String(localized: "Top of the page"),
                              follow: $follow)
                }
            }
        }
        .onChange(of: book?.voiceId) { _, _ in
            // The voice changed while this book was playing: carry on in the new voice from the same line
            // (spec 3.4, 3.6).
            guard playback.setKey == bookKey, let book, playback.now?.track.voiceId != book.voiceId else { return }
            let wasPlaying = playback.isPlaying
            playback.saveNow()
            // If the new voice can't place it, stop rather than leave the old voice playing under a bar
            // that names the new one (step 8 review, finding 6).
            if !(wasPlaying && start(.resume)) { playback.stop() }
        }
        .onChange(of: playback.jumps) { _, _ in
            // Moved somewhere new: the hold on a page that started a line early is over.
            earliestPage = nil
            earlyStartRow = nil
            // Next, Previous or the lock screen moved to another recording: follow it even with Follow off
            // (as a set does, step 6 review, finding 5; step 8 review, finding 10).
            // Before the recording's first line, its first line's page (downloads review, finding 2).
            guard isLoaded, !holdFollow, let id = playback.playingLineId ?? playback.entries.first?.lineId,
                  let place = dataService.index?.locate(id), place.source == source, place.page != number else { return }
            number = place.page
        }
        .onChange(of: playback.isPlaying) { _, _ in leftPlace = false }     // played, paused or failed with this page open
        .sheet(item: $sharing) { ShareSheet(item: $0) }
        .sheet(item: $recordingFrom) { line in
            RecordShabadView(lineId: line.id, start: .page, dataService: dataService, playback: playback, theme: theme, onSaved: { _ in })
        }
        .onChange(of: keepAwake) { _, awake in ScreenAwake.set(awake, for: awakeHolder) }
        .onAppear { ScreenAwake.set(keepAwake, for: awakeHolder) }
        .onDisappear { ScreenAwake.set(false, for: awakeHolder) }
        .background(theme.backgroundColor)
        .screenTitle(title, theme: theme)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .appToolbar(gear: .options { showOptions = true })
        .sheet(isPresented: $showOptions) {
            ReadingOptionsSheet(library: library, settings: settings,
                                options: ReadingOptions(lines: items.map(\.line), voice: book?.voice ?? "", voices: voices,
                                                        onChooseVoice: { settings.preferredVoices[bookKey] = $0 }),
                                theme: theme)
        }
        #if DEBUG
        // Test aid: launch with "-ABRecord" to open Record this shabad on the line the page opened at.
        .task { if ProcessInfo.processInfo.arguments.contains("-ABRecord"), let focusLine { recordingFrom = RecordingLine(id: focusLine) } }
        .task {
            // Test aid: launch with "-ABPlay <seconds>" to play the book from this page, that far past the
            // page's start.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-ABPlay"), i + 1 < args.count, let seconds = Double(args[i + 1]), !isLoaded {
                start(.page)
                if seconds > 0 { playback.skip(seconds) }
            }
        }
        #endif
    }

    private func lineAnchor(_ id: Int) -> String { "line-\(id)" }

    /// The recordings of the shabad that starts at this row, or that the page opens in the middle of.
    private func cards(above item: ReaderItem) -> [FamilyVoiceStore.Recording] {
        guard !family.recordings.isEmpty, let shabad = item.line.s, item.id == 0 || item.shabadBreak else { return [] }
        return family.recordings(source: source, shabad: shabad)
    }

    // MARK: Playing

    private enum StartPoint {
        /// The top of this page.
        case page
        /// The book's saved place, by time in the same voice or by line in another (spec 3.4).
        case resume
        /// A tapped line, or the next line after it that the recording times.
        case line(Int)
    }

    /// Load the whole book and play from a point in it. False when the point can't be placed.
    @discardableResult
    private func start(_ point: StartPoint) -> Bool {
        earliestPage = nil
        earlyStartRow = nil
        guard let book, let audio = dataService.audio else { return false }
        let loader: (Int) -> [TimingEntry] = { [dataService] in dataService.timing(track: $0) }
        var at: (index: Int, seconds: Double)?
        switch point {
        case .page:
            at = PlaybackLogic.start(ofPage: number, in: book)
        case .resume:
            if playback.setKey == bookKey { playback.saveNow() }     // from where it is now, not 5 s ago
            at = savedPlace.flatMap { PlaybackLogic.resume(place: $0, in: book, entries: loader) }
        case .line(let id):
            at = lineStart(id, in: book, loader)
            if at == nil {
                // No recording has this line, such as the Dasam Granth's last 94 (breaker finding 11).
                showLineNote(String(localized: "This line has no recording."))
                return false
            }
        }
        guard let at = at ?? PlaybackLogic.start(ofPage: number, in: book) else { return false }
        // Picking up where the Sehaj Paath stopped (from the home screen's Continue) carries it on; any other
        // play here is looking something up and leaves the Sehaj Paath's place alone.
        var sehaj = false
        if case .resume = point, let s = playback.places.place(forSet: PlaybackLogic.sehajKey(source: source))?.place,
           let r = savedPlace, s.track == r.track, abs(s.seconds - r.seconds) < 10 {
            sehaj = true
        }
        holdFollow = false
        if case .page = point { earliestPage = number }      // only once the load is sure (review finding 1)
        playback.load(items: dataService.bookPlaylist(book), at: at.index, setKey: bookKey, setName: bookName,
                      baseURL: audio.baseUrl, startAt: at.seconds, autoplay: true, timing: loader, sehaj: sehaj)
        playback.startedBy = awakeHolder
        return true
    }

    /// Where a line on this page starts: in the first recording covering the page that times it, at
    /// that line, or the next line it lights.
    private func lineStart(_ id: Int, in book: BookAudio, _ loader: (Int) -> [TimingEntry]) -> (index: Int, seconds: Double)? {
        for i in PlaybackLogic.recordings(coveringPage: number, in: book) {
            let entries = loader(book.recordings[i].track)
            if let entry = entries.first(where: { $0.lineId == id }),
               let seconds = PlaybackLogic.startTime(fromRow: entry.row, in: entries) {
                return (i, seconds)
            }
        }
        return nil
    }

    /// A short note above the player, read out by VoiceOver, gone after 4 seconds (review finding 8).
    private func showLineNote(_ note: String) {
        lineNoteTask?.cancel()
        lineNote = note
        AccessibilityNotification.Announcement(note).post()
        lineNoteTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            lineNote = nil
        }
    }

    /// Tap-to-play (spec 3.3).
    private func playFrom(_ item: ReaderItem) {
        guard book != nil else { return }
        // A tapped line is looking something up, so it leaves the Sehaj Paath (Nikhil, Nov 29). Only when
        // something plays: a line with no recording changes nothing (review finding 3).
        // It leaves first: leaving saves the place, which is then still where the paath was, not the tapped line.
        if isLoaded, let entry = playback.entries.first(where: { $0.lineId == item.line.id }) {
            playback.leaveSehaj()
            if playback.playRow(entry.row) {
                holdFollow = false
                playback.startedBy = awakeHolder
                return
            }
        }
        if start(.line(item.line.id)) { playback.leaveSehaj() }
    }

    // MARK: Turning pages

    private var pageButtons: some View {
        HStack {
            Button {
                turn(-1)
            } label: {
                // String(...) so SwiftUI doesn't format the number as "1,385".
                Label(isGranth ? String(localized: "Ang \(String(number - 1))") : String(localized: "Page \(String(number - 1))"), systemImage: "chevron.left")
            }
            .disabled(number <= 1)
            .opacity(number <= 1 ? 0 : 1)
            Spacer()
            Button {
                turn(1)
            } label: {
                HStack(spacing: 4) {
                    Text(isGranth ? String(localized: "Ang \(String(number + 1))") : String(localized: "Page \(String(number + 1))"))
                    Image(systemName: "chevron.right")
                }
            }
            .disabled(number >= lastPage)
            .opacity(number >= lastPage ? 0 : 1)
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(theme.accentColor)
    }

    private func turn(_ step: Int) {
        let next = number + step
        guard (1...lastPage).contains(next) else { return }
        number = next
        updateLeftPlace()
    }
}
