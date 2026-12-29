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
    /// Opened from a set's player: Play and a tapped line play the set from this bani (spec 3.3).
    var set: BaniSet? = nil
    /// A set's player keeps the share sheet itself, since it swaps this reader when the set moves on
    /// (step 9 review, finding 16).
    var shareHost: Binding<ShareItem?>? = nil
    /// The same for the Options panel (review finding 4).
    var optionsHost: Binding<ReadingOptions?>? = nil

    @State private var items: [ReaderItem] = []
    /// The screen row of each bani row shown, for lighting and scrolling to the recited line.
    @State private var itemOfRow: [Int: Int] = [:]
    @AppStorage("followAlong") private var follow = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lengthVaries = false
    @State private var loadFailed = false
    @State private var showLengthPicker = false
    @AppStorage("hasSeenLengthNote") private var hasSeenLengthNote = false
    @State private var awakeHolder = UUID()
    @State private var sharing: ShareItem?
    @State private var options: ReadingOptions?
    /// Family voices (#667): the Add a family voice sheet.
    @State private var addingFamilyVoice = false
    /// Learn (#645): the lines a lesson can teach in the chosen voice, and the lesson open, by where it starts.
    @State private var lessonLines: [LearnLesson.LessonLine] = []
    @State private var lessonStart: LessonStart?
    @Environment(LearnProgress.self) private var learnProgress

    private var summary: BaniSummary? { dataService.baniSummary(id: baniId) }

    private var optionsBinding: Binding<ReadingOptions?> { optionsHost ?? $options }

    private var currentOptions: ReadingOptions {
        let adding = $addingFamilyVoice
        return ReadingOptions(lines: items.map(\.line), voice: recording?.voice ?? "", voiceId: recording?.voiceId,
                              voices: voices.map { VoiceChoice(id: $0.voiceId, name: $0.voice) },
                              onChooseVoice: { [baniId, settings] in settings.preferredVoices[String(baniId)] = $0 },
                              showsLength: lengthVaries,
                              onAddFamilyVoice: { adding.wrappedValue = true })
    }

    /// What the Options panel shows changes when this does.
    private var optionsKey: String {
        "\(baniId)|\(items.count)|\(recording?.voiceId ?? 0)|\(voices.map(\.voiceId))|\(lengthVaries)"
    }
    private var name: String { summary?.name ?? String(localized: "Bani") }

    // MARK: Learn (#645)

    struct LessonStart: Identifiable {
        let index: Int
        var id: Int { index }
    }

    /// The bani's lines a lesson can teach in the chosen voice: shown at this length, lit in its timing, with words.
    private func makeLessonLines() -> [LearnLesson.LessonLine] {
        guard let recording, recording.isTimed else { return [] }
        var timed: [Int: TimingEntry] = [:]
        for e in dataService.timing(track: recording.track) where e.passed && timed[e.row] == nil { timed[e.row] = e }
        return items.compactMap { item in
            // A line over 28 seconds doesn't fit the model's 30-second window, so it can't be marked (review finding 11).
            guard let row = item.baniRow, let e = timed[row], e.end - e.start <= 28 else { return nil }
            let words = PaathTiming.spokenRoman(item.line.r)
            guard !words.isEmpty else { return nil }
            let all = item.line.g.split(separator: " ").map(String.init)
            let gurmukhi = ReaderLogic.spokenWordIndices(all, script: .gurmukhi).map { all[$0] }
            return LearnLesson.LessonLine(row: row, line: item.line, start: e.start, end: e.end, words: words,
                                          gurmukhiWords: gurmukhi.count == words.count ? gurmukhi : nil)
        }
    }

    /// Learn, Learning or Learned, as GitaVani's Learn button shows a verse's progress.
    private var learnLabel: String {
        switch learnProgress.status(bani: baniId, rows: lessonLines.map(\.row)) {
        case .new: String(localized: "Learn")
        case .learning: String(localized: "Learning")
        case .learned: String(localized: "Learned")
        }
    }

    /// Learn from here is offered on a line a lesson has, or one with such a line after it.
    private func canLearn(from item: ReaderItem) -> Bool {
        guard let last = lessonLines.last?.row else { return false }
        return (item.baniRow ?? 0) <= last
    }

    /// Opens a lesson: at a line's row (Learn from here), or where the last lesson reached.
    private func learn(from row: Int?) {
        let rows = lessonLines.map(\.row)
        let index: Int
        if let row {
            guard let at = rows.firstIndex(where: { $0 >= row }) else { return }     // past the last line a lesson has
            index = at
        } else {
            index = learnProgress.startIndex(bani: baniId, rows: rows)
        }
        lessonStart = LessonStart(index: index)
    }
    private var size: CGFloat { CGFloat(settings.scaledFontSize) }

    /// The recording for this bani at the chosen length and voice, with the fallback rule (spec 3.6).
    private var choice: (track: AudioTrack, fellBack: Bool)? {
        dataService.recording(forBani: baniId, length: settings.traditionLength, preferredVoice: settings.voice(forBani: baniId))
    }
    private var recording: AudioTrack? { choice?.track }
    /// The recording has line timings; without them nothing lights, and tap-to-play and Follow are
    /// hidden (spec 3.3).
    private var timed: Bool { recording?.isTimed ?? true }
    /// The voices that recite this bani at this length, for the picker.
    private var voices: [AudioTrack] {
        PlaybackLogic.voices(forBani: baniId, length: settings.traditionLength.rawValue, in: dataService.tracks)
    }
    /// "Bhai Jarnail Singh at Taksal length" when the chosen voice doesn't recite this length (spec 3.6).
    private var fallbackNote: String? {
        guard let choice, choice.fellBack else { return nil }
        return String(localized: "\(localizedName(choice.track.voice)) at \(settings.traditionLength.label) length")
    }
    /// This bani has recordings, just not at the chosen length.
    private var hasRecordingsElsewhere: Bool { recording == nil && dataService.tracks.contains { $0.bani == baniId } }
    private var isLoaded: Bool { playback.now?.baniId == baniId && playback.now?.track.track == recording?.track }
    /// Something else is playing: another bani, or this bani's recording at the length it had before.
    private var otherPlaying: Bool { playback.isPlaying && !isLoaded }
    /// Keep the screen awake while reading along (spec 3.3): only while this bani's recording plays.
    private var keepAwake: Bool { isLoaded && playback.isPlaying }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                if lengthVaries && !hasSeenLengthNote && settings.traditionLength != .buddhaDal {   // nothing longer to recite (breaker finding 5)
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
                    // Follow off turns off the highlight too, not only the page moving (Nikhil, Dec 5, #712).
                    let lit = follow && isLoaded && item.baniRow != nil && playback.litRow == item.baniRow
                    GurbaniLineView(item: item, library: library, settings: settings, theme: theme,
                                    lit: lit,
                                    marked: follow && isLoaded && item.baniRow != nil && playback.litRow == nil && playback.playingRow == item.baniRow,
                                    playback: lit ? playback : nil)
                        .padding(.top, item.shabadBreak ? size * 1.3 : size * 0.7)
                        .id(item.id)
                        .contentShape(Rectangle())
                        .onTapGesture { playFrom(item) }
                        .modifier(LineMenu(line: item.line, place: sharePlace(item.line), library: library, settings: settings,
                                           theme: theme, onPlay: recording == nil || !timed ? nil : { playFrom(item) }, sharing: shareHost ?? $sharing,
                                           onLearn: canLearn(from: item) ? { learn(from: item.baniRow) } : nil))
                        .accessibilityActions {
                            if recording != nil && timed {
                                Button("Play from this line") { playFrom(item) }
                            }
                            if canLearn(from: item) {
                                Button("Learn from here") { learn(from: item.baniRow) }
                            }
                        }
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 48)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .onChange(of: playback.playingRow) { _, row in
            // The line playing, lit or not: a line whose timing failed keeps the shabad in view (spec 3.3).
            guard follow, isLoaded, let row, let item = itemOfRow[row] else { return }
            // Reduce Motion: jump instead of gliding (spec 3.2).
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { proxy.scrollTo(item, anchor: .center) }
        }
        .onChange(of: follow) { _, on in
            // Turning Follow back on goes straight to the line being recited (#712).
            guard on, isLoaded, let row = playback.playingRow, let item = itemOfRow[row] else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { proxy.scrollTo(item, anchor: .center) }
        }
        .onChange(of: itemOfRow) { _, rows in
            // Opening the bani: show the line playing, lit or not, else the saved place (spec 3.4).
            // At a length without that line, the next one shown, as "Continue from" names it.
            let row = (isLoaded ? playback.playingRow : playback.places.place(forBani: baniId)?.row)
                .flatMap { PlaybackLogic.continueRow(saved: $0, shown: rows.keys.sorted()) }
            if let row, let item = rows[row] { proxy.scrollTo(item, anchor: .center) }
        }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
            if otherPlaying {
                PlayingElsewhereStrip(playback: playback, theme: theme)
            }
            if let recording {
                PlayerBar(playback: playback, theme: theme, isLoaded: isLoaded, voice: recording.voice,
                          voices: voices.map { VoiceChoice(id: $0.voiceId, name: $0.voice) },
                          onChooseVoice: { settings.preferredVoices[String(baniId)] = $0 },
                          fallbackNote: fallbackNote,
                          continueLine: isLoaded ? nil : continueLine,
                          onPlay: { start(resume: true) },
                          onResume: { if set == nil { playback.keepPlace() } },    // opened on its own after its set ended: this bani
                          onStartOver: {
                              playback.places.clear(forBani: baniId)
                              start(resume: false)
                          },
                          timed: timed,
                          follow: $follow,
                          onAddFamilyVoice: { addingFamilyVoice = true },
                          voiceId: recording.voiceId,
                          learnLabel: lessonLines.isEmpty ? nil : learnLabel,
                          onLearn: lessonLines.isEmpty ? nil : { learn(from: nil) })
            } else if hasRecordingsElsewhere {
                Text("No recording at this length")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryTextColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(theme.cardBackgroundColor.ignoresSafeArea(edges: .bottom))
            }
            }
        }
        // A voice or length change while this bani plays is handled in ContentView.refreshPlaying, so it
        // works from any screen (breaker finding 7).
        .sheet(item: $sharing) { ShareSheet(item: $0) }       // unused when a set's player hosts it
        .onChange(of: keepAwake) { _, awake in ScreenAwake.set(awake, for: awakeHolder) }
        .onAppear { ScreenAwake.set(keepAwake, for: awakeHolder) }
        .onDisappear { ScreenAwake.set(false, for: awakeHolder) }
        .background(theme.backgroundColor)
        .screenTitle(name, theme: theme)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .appToolbar(gear: .options { optionsBinding.wrappedValue = currentOptions })
        .sheet(item: $options) { ReadingOptionsSheet(library: library, settings: settings, options: $0, theme: theme) }  // unused when a set's player hosts it
        .task(id: "\(recording?.track ?? 0)|\(items.count)|\(recording?.isTimed ?? false)") { lessonLines = makeLessonLines() }
        .fullScreenCover(item: $lessonStart) { start in
            if let recording {
                LessonView(baniId: baniId, baniName: name, lines: lessonLines, startIndex: start.index, track: recording,
                           dataService: dataService, playback: playback, theme: theme)
            }
        }
        .sheet(isPresented: $addingFamilyVoice) {
            AddFamilyVoiceView(baniId: baniId, baniName: name, dataService: dataService, playback: playback, settings: settings,
                               theme: theme) { [baniId, settings] voiceId in settings.preferredVoices[String(baniId)] = voiceId }
        }
        // An open panel follows what's on screen: lines loading, another voice, the set moving on.
        .onChange(of: optionsKey, initial: true) {
            if optionsBinding.wrappedValue != nil { optionsBinding.wrappedValue = currentOptions }
        }
        #if DEBUG
        .task {
            // Test aid: launch with "-ABOptions" to open the options panel, for screenshots.
            if ProcessInfo.processInfo.arguments.contains("-ABOptions") { optionsBinding.wrappedValue = currentOptions }
            // Test aid: launch with "-ABAddVoice" to open Add a family voice, for screenshots.
            if ProcessInfo.processInfo.arguments.contains("-ABAddVoice") { addingFamilyVoice = true }
            // Test aid: launch with "-ABLearn" to open a lesson once the bani's lines and timing are in.
            if ProcessInfo.processInfo.arguments.contains("-ABLearn") {
                for _ in 0..<50 where lessonLines.isEmpty { try? await Task.sleep(for: .milliseconds(100)) }
                if !lessonLines.isEmpty { learn(from: nil) }
            }
            // Test aid: launch with "-ABPlayRow <row>" to play this bani from that row once its lines load.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-ABPlayRow"), i + 1 < args.count, let row = Int(args[i + 1]) {
                for _ in 0..<50 where items.isEmpty { try? await Task.sleep(for: .milliseconds(100)) }
                start(resume: false, atRow: row)
            }
        }
        #endif
        .task(id: settings.traditionLength) {
            let result = await dataService.readerItems(baniId: baniId, lengthIndex: settings.traditionLength.flagIndex)
            // A newer length was picked while this one loaded: its own task will fill the screen.
            guard !Task.isCancelled else { return }
            guard let result else {
                loadFailed = true
                return
            }
            loadFailed = false
            items = result.items
            lengthVaries = result.lengthVaries
            var rows: [Int: Int] = [:]
            for item in result.items { if let row = item.baniRow { rows[row] = item.id } }
            itemOfRow = rows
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
                        Text("Traditions recite Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti at different lengths. Your choice changes both the text and the recording.")
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryTextColor)
                        TraditionLengthPicker(settings: settings, theme: theme)
                    }
                    .padding()
                }
                .background(theme.backgroundColor)
                .screenTitle("Tradition length", theme: theme)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showLengthPicker = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    /// The saved line in the reader's letters, for "Continue from".
    private var continueLine: String? {
        guard let place = playback.places.place(forBani: baniId) else { return nil }
        let row = place.row.flatMap { PlaybackLogic.continueRow(saved: $0, shown: items.compactMap(\.baniRow)) }
        // Past the last line this length shows, the same recording still carries on from its time.
        let pastTheEnd = place.row != nil && row == nil && !items.isEmpty
        if !timed || pastTheEnd || (place.row == nil && place.lineId == nil) {
            // No line to name: the time (Continue resumes by time, spec 3.3), and only for this same
            // recording, since another one starts from its top (step 9 review, finding 11).
            guard place.track == recording?.track else { return nil }
            let s = Int(place.seconds)
            return s > 0 ? String(format: "%d:%02d", s / 60, s % 60) : nil
        }
        let item = items.first { row != nil && $0.baniRow == row } ?? items.first { $0.line.id == place.lineId }
        return item.map { $0.line.shortText }
    }

    /// Load this bani's recording and play: from a row, from the saved place (by time, or by row after a
    /// change of voice or length, spec 3.4), or from the top.
    private func start(resume: Bool, atRow row: Int? = nil) {
        guard let recording, let audio = dataService.audio else { return }
        if playback.now?.baniId == baniId { playback.saveNow() }    // resume from where it is now, not 5 s ago
        let timing = dataService.timing(track: recording.track)
        var startAt = 0.0
        if let row {
            startAt = PlaybackLogic.startTime(fromRow: row, in: timing) ?? 0
        } else if resume, let place = playback.places.place(forBani: baniId) {
            startAt = PlaybackLogic.resumeTime(place: place, track: recording.track, entries: timing)
        }
        if let set {
            // Play the set from this bani: its other banis follow (spec 3.3).
            let items = dataService.playlist(forSet: set, length: settings.traditionLength, voices: settings.voice(forBani:))
            if let at = items.firstIndex(where: { $0.baniId == baniId }) {
                playback.load(items: items, at: at, setKey: set.key, setName: set.displayName, baseURL: audio.baseUrl,
                              startAt: startAt, autoplay: true)
                return
            }
        }
        playback.load(track: recording, baseURL: audio.baseUrl, timing: timing, baniId: baniId, title: name,
                      startAt: startAt, autoplay: true)
    }

    /// The share card's place: the bani, and the ang or page when the line is in a book.
    private func sharePlace(_ line: Line) -> String {
        guard let page = dataService.pageTitle(line: line.id) else { return name }
        return "\(name), \(page)"      // "Japji Sahib, Ang 2", "Jaap Sahib, Dasam Granth, page 3"
    }

    /// Tap-to-play (spec 3.3): from this line, or the next line the recording times.
    private func playFrom(_ item: ReaderItem) {
        guard recording != nil, timed, let row = item.baniRow else { return }
        if isLoaded {
            playback.playRow(row)
        } else {
            start(resume: false, atRow: row)
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            if AppLanguage.isPunjabi, let gurmukhi = summary?.g, !gurmukhi.isEmpty {
                // In Punjabi the name is already Gurmukhi: show it once, in Sant Lipi.
                Text(ReaderLogic.displayGurmukhi(gurmukhi))
                    .font(GurmukhiFont.font(size: 26 * settings.dynamicTypeScale))
                    .foregroundStyle(theme.primaryTextColor)
            } else {
                Text(name)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(theme.primaryTextColor)
                if let gurmukhi = summary?.g {
                    Text(ReaderLogic.displayGurmukhi(gurmukhi))
                        .font(GurmukhiFont.font(size: 22 * settings.dynamicTypeScale))
                        .foregroundStyle(theme.secondaryTextColor)
                }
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
