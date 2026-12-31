import AVFoundation
import MediaPlayer
import UIKit

/// Plays a bani's recording, or a set's recordings back to back, with their line timings (spec 3.3,
/// 3.5, 5). The playlist lives here in plain Swift; the AVQueuePlayer holds only the recording playing
/// and the next one, so the next bani in a set is buffered before this one ends. The lit row follows the
/// audio clock. The lock screen, Control Center and headphones can play, pause, skip 15 seconds and
/// scrub. The voice keeps its pitch at every speed, and the speed holds through a pause. The place is
/// saved every few seconds, on pause, on an interruption and when the app goes to the background
/// (spec 3.4). The rules live in PlaybackLogic, in plain Swift, so the tests can run them.
@Observable
final class PlaybackService {

    struct NowPlaying: Equatable {
        let track: AudioTrack
        let baniId: Int
        let title: String
    }

    /// One recording in the playlist, with its timings. A whole book's items come with no timings and
    /// get them from the playlist's loader as each one comes up: Prof Sethi's book is 1,430 recordings.
    struct Item: Equatable {
        let track: AudioTrack
        /// 0 for a whole book's recording.
        let baniId: Int
        let title: String
        var entries: [TimingEntry]
    }

    /// The playlist: one item for a bani, one per bani for a set.
    private(set) var items: [Item] = []
    private(set) var index = 0
    /// The set playing, by key, when a set is playing.
    private(set) var setKey: String?
    private(set) var setName: String?

    var now: NowPlaying? {
        items.indices.contains(index) ? NowPlaying(track: items[index].track, baniId: items[index].baniId, title: items[index].title) : nil
    }
    var entries: [TimingEntry] { items.indices.contains(index) ? items[index].entries : [] }
    var hasNextBani: Bool { setKey != nil && index + 1 < items.count }
    var hasPreviousBani: Bool { setKey != nil && index > 0 }
    /// Bumped when the listener moves to another bani in a set (Next, Previous, the lock screen), so the
    /// set's screen follows even with Follow off (step 6 review, finding 5).
    private(set) var jumps = 0
    private(set) var isPlaying = false
    /// The stream is buffering.
    /// True once the player has waited 15 seconds for the stream: the player says it's waiting for the
    /// internet (breaker finding 6).
    private(set) var stalled = false
    @ObservationIgnored private var stallTask: Task<Void, Never>?
    /// A new recording starts its 15 seconds afresh, even if the player was already waiting (review finding 4).
    private func restartStallTimer() {
        stalled = false
        stallTask?.cancel()
        guard isWaiting else { return }
        stallTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled, let self, self.isWaiting else { return }
            self.stalled = true
        }
    }

    private(set) var isWaiting = false {
        didSet {
            if isWaiting != oldValue { updateNowPlaying() }
            if isWaiting && !oldValue {
                stallTask?.cancel()
                stallTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .seconds(15))
                    guard !Task.isCancelled, let self, self.isWaiting else { return }
                    self.stalled = true
                }
            } else if !isWaiting {
                stallTask?.cancel()
                stalled = false
            }
        }
    }
    private(set) var time: Double = 0
    private(set) var duration: Double = 0
    /// The bani row lit now, or nil (before the first line, or on a line whose timing failed its check).
    private(set) var litRow: Int?
    /// The line lit now, by ID: how a page of a whole book finds it (step 8).
    private(set) var litLineId: Int?
    /// The word being recited in the lit line, counting its spoken words from 0, with its entry's word
    /// count (#673). Nil when the line lights as a whole. Only the lit line's view reads it, so a new word
    /// redraws that one line.
    private(set) var litWord: PlaybackLogic.LitWord?
    /// The entry playing now, lit or not, by bani row and by line ID: the screen keeps it in view, and
    /// marks it when it isn't lit (spec 3.3).
    private(set) var playingRow: Int?
    private(set) var playingLineId: Int?
    /// A whole book is playing: its key is "book.G" or "book.D" (PlaybackLogic.bookKey).
    var isBook: Bool { setKey?.hasPrefix("book.") == true }
    /// A recording of a shabad is playing (#804). It isn't what Continue goes on with, and it keeps no place.
    var isShabadRecording: Bool { now.map { $0.baniId == 0 && FamilyVoiceStore.isFamily($0.track.track) } ?? false }
    /// The book is playing as the Sehaj Paath, started from Play all or Continue on the book's screen: its
    /// place is also kept apart, and looking up a shabad elsewhere doesn't move it (Nikhil, Nov 29).
    private(set) var isSehaj = false
    /// The book page's screen that last started or resumed the playing, by its own ID: another page of the book,
    /// left open under it, knows on the way back that the paath has moved.
    @ObservationIgnored var startedBy: UUID?
    /// A line's place for the lock screen ("Ang 123"), set by the app; used while a book plays.
    var lineTitle: ((Int) -> String?)?
    /// A plain sentence when the recording can't play. The next Play tries again.
    private(set) var problem: String?
    /// The bani played most recently, for the home screen's Continue (spec 3.4).
    private(set) var lastBani: Int?
    /// The set played most recently, when the last thing played was part of a set.
    private(set) var lastSet: String?

    var speed: Float {
        didSet {
            UserDefaults.standard.set(speed, forKey: "playbackSpeed")
            player.defaultRate = speed
            if isPlaying { player.rate = speed }
            updateNowPlaying()
        }
    }

    let places = PlaceStore()
    let downloads: DownloadStore
    /// Family voices (#667): their recordings play from Voices on the phone.
    let family: FamilyVoiceStore

    private let player = AVQueuePlayer()
    private var currentItem: AVPlayerItem?
    private var queuedItem: AVPlayerItem?
    private var baseURL = ""
    private var currentEntry: Int?
    /// The recording reached its end. Its place was cleared, and nothing is saved until it plays again.
    private var finished = false
    /// A set or a book played to its end, and nothing was chosen in it since: Play starts it again from its first
    /// recording, not the last one over (Nikhil, Dec 28). A line tapped, the slider or Previous still plays there.
    private(set) var startsOver = false
    private var wasPlayingBeforeInterruption = false
    private var timeObserver: Any?
    private var statusObservation: NSKeyValueObservation?
    private var itemObservation: NSKeyValueObservation?
    private var itemObservers: [NSObjectProtocol] = []
    private var lastSaved = Date.distantPast
    /// What's loaded hasn't asked for its downloads yet: the next Play does.
    private var downloadsDue = false
    /// Loads a recording's timings by track, for a playlist whose items come without them.
    private var timingLoader: ((Int) -> [TimingEntry])?
    /// The lock screen's title while a book plays, so it's updated only when the page changes.
    private var bookTitle: String?

    init(downloads: DownloadStore, family: FamilyVoiceStore) {
        self.downloads = downloads
        self.family = family
        let saved = UserDefaults.standard.float(forKey: "playbackSpeed")
        speed = PlaybackLogic.speeds.contains(saved) ? saved : 1
        player.defaultRate = speed
        player.automaticallyWaitsToMinimizeStalling = true
        lastBani = places.lastBani
        lastSet = places.lastSet
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        observePlayer()
        observeSession()
        configureRemoteCommands()
        #if DEBUG
        // Test aid: launch with "-ABHeadphonesNext <seconds>[,<seconds>]" to press Next on the headphones that long
        // after launch.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-ABHeadphonesNext"), i + 1 < args.count {
            for seconds in args[i + 1].split(separator: ",").compactMap({ Double($0) }) {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .seconds(seconds))
                    self?.nextBani()
                }
            }
        }
        #endif
    }

    // MARK: Loading and controls

    /// Load one bani's recording, start at `startAt` seconds, and play when asked.
    func load(track: AudioTrack, baseURL: String, timing: [TimingEntry], baniId: Int, title: String,
              startAt: Double, autoplay: Bool) {
        load(items: [Item(track: track, baniId: baniId, title: title, entries: timing)], at: 0,
             setKey: nil, setName: nil, baseURL: baseURL, startAt: startAt, autoplay: autoplay)
    }

    /// Load a playlist (a set, spec 3.3) at one of its items. Starting a set downloads the whole set (spec 4.3).
    func load(items newItems: [Item], at start: Int, setKey key: String?, setName name: String?, baseURL: String,
              startAt: Double, autoplay: Bool, timing loader: ((Int) -> [TimingEntry])? = nil, sehaj: Bool = false) {
        saveNow()           // the session before, with its own Sehaj Paath state
        isSehaj = sehaj
        self.baseURL = baseURL
        timingLoader = loader
        bookTitle = nil
        items = newItems
        index = min(max(0, start), max(0, newItems.count - 1))
        setKey = key
        setName = name
        finished = false
        startsOver = false
        restartStallTimer()
        guard !items.isEmpty, makeItems(at: startAt) else { return }
        // Loaded paused (another voice or length chosen while paused): nothing downloads until it plays.
        downloads.allowPlayAhead()
        if autoplay { downloadAhead() }
        downloadsDue = !autoplay
        updateRemoteCommands()
        updateNowPlaying()
        if autoplay { play() }
    }

    /// Fresh player items for the current recording (at `seconds`) and the next one. Also how a failed
    /// stream is retried: a failed AVPlayerItem can't play again.
    @discardableResult
    private func makeItems(at seconds: Double) -> Bool {
        fillEntries(index)
        guard let item = playerItem(for: items[index]) else {
            problem = String(localized: "This recording is missing from the app.")
            return false
        }
        problem = nil
        // After a queue runs out, AVQueuePlayer keeps its rate, so a new item would start by itself while
        // the screen shows Play (re-review, finding 1). Play starts it.
        if !isPlaying { player.pause() }
        player.removeAllItems()
        player.insert(item, after: nil)
        currentItem = item
        queuedItem = nil
        observeItem(item)
        enqueueNext()
        duration = items[index].track.duration ?? 0
        setTime(max(0, seconds))
        if time > 0 {
            player.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        }
        return true
    }

    /// A family recording's file, else the downloaded file when there is one, else the stream from R2.
    private func playerItem(for item: Item) -> AVPlayerItem? {
        let url: URL
        if FamilyVoiceStore.isFamily(item.track.track) {
            // Only ever from the phone: a removed family recording has nowhere else to come from (review finding 4).
            guard let own = family.fileURL(track: item.track.track) else { return nil }
            url = own
        } else if let local = downloads.localURL(for: item.track) {
            url = local
        } else if let remote = item.track.url(base: baseURL) {
            url = remote
        } else {
            return nil
        }
        let playerItem = AVPlayerItem(url: url)
        playerItem.audioTimePitchAlgorithm = .timeDomain      // natural pitch at 0.25x to 2x (spec 3.5)
        return playerItem
    }

    private func enqueueNext() {
        guard index + 1 < items.count, let next = playerItem(for: items[index + 1]) else { return }
        player.insert(next, after: currentItem)
        queuedItem = next
    }

    /// Give an item its timings from the loader if it came without them (a whole book's recordings).
    private func fillEntries(_ i: Int) {
        guard items.indices.contains(i), items[i].entries.isEmpty, let timingLoader else { return }
        items[i].entries = timingLoader(items[i].track.track)
    }

    /// Keep the recordings on the phone (spec 4.3), one at a time so the stream playing keeps the
    /// bandwidth: the one playing first, then the next, then the rest of a set (step 6 review, finding 9).
    /// A whole book keeps only the one playing and the next: the book downloads in one go from Settings
    /// (spec 3.6), not by playing.
    private func downloadAhead() {
        downloadsDue = false
        guard items.indices.contains(index) else { return }
        let order = isBook ? Array(items[index..<min(items.count, index + 2)]) : Array(items[index...] + items[..<index])
        downloads.download(order.map(\.track).filter { !FamilyVoiceStore.isFamily($0.track) }, baseURL: baseURL, playAhead: true)
    }

    /// The voice or length changed while this playlist is loaded (spec 3.4, 3.6): take the playlist
    /// rebuilt with the new choices. The bani playing carries on in its new recording from the same line;
    /// the banis after it get theirs. When the bani playing has no recording at the new length, it pauses
    /// and the old playlist stays until the next Play (step 6 review, finding 4).
    func replacePlaylist(_ newItems: [Item]) {
        guard let now, newItems != items else { return }
        guard let i = newItems.firstIndex(where: { $0.baniId == now.baniId }) else {
            stop()
            return
        }
        let wasPlaying = isPlaying
        let oldNext = items.indices.contains(index + 1) ? items[index + 1].track.track : nil
        saveNow()
        items = newItems
        index = i
        fillEntries(index)
        if newItems[i].track.track == now.track.track {
            // Same recording playing: replace the queued next bani only when its recording changed, and
            // only while our item is still in the player (not after a failure or the end; Play rebuilds then).
            let newNext = newItems.indices.contains(i + 1) ? newItems[i + 1].track.track : nil
            if newNext != oldNext, let currentItem, player.items().contains(currentItem) {
                if let queuedItem { player.remove(queuedItem) }
                queuedItem = nil
                enqueueNext()
            }
        } else {
            startsOver = false      // a new voice chosen after the set ended: Play is to hear it
            let startAt = places.place(forBani: now.baniId).map {
                PlaybackLogic.resumeTime(place: $0, track: items[i].track.track, entries: items[i].entries)
            } ?? 0
            guard makeItems(at: startAt) else { return }
            if wasPlaying { play() }
        }
        if wasPlaying { downloadAhead() } else { downloadsDue = true }
        updateRemoteCommands()
        updateNowPlaying()
    }

    /// A family voice loaded before its timing was done has its timings now: take them, so its lines light and
    /// a tap plays from them without loading it again.
    func takeTimings(_ timings: (Int) -> [TimingEntry], tracks: [AudioTrack]) {
        var changed = false
        for i in items.indices where items[i].entries.isEmpty && FamilyVoiceStore.isFamily(items[i].track.track) {
            let entries = timings(items[i].track.track)
            guard !entries.isEmpty else { continue }
            let track = tracks.first { $0.track == items[i].track.track } ?? items[i].track
            items[i] = Item(track: track, baniId: items[i].baniId, title: items[i].title, entries: entries)
            if i == index { changed = true }
        }
        if changed { setTime(time) }
    }

    /// Stop treating what plays as the Sehaj Paath, leaving its place where it is: a line tapped elsewhere
    /// in the book is looking something up.
    func leaveSehaj() {
        guard isSehaj else { return }
        saveNow()
        isSehaj = false
    }

    /// Unload what's playing, keeping its saved place: the bani playing has no recording at the length
    /// now chosen. Pausing alone would let the lock screen's Play resume the old recording under text at
    /// the new length (re-review, finding 5). Continue picks up from the saved place.
    func stop() {
        pause()
        player.removeAllItems()
        currentItem = nil
        queuedItem = nil
        items = []
        index = 0
        startsOver = false
        setKey = nil
        setName = nil
        problem = nil
        litRow = nil
        litLineId = nil
        litWord = nil
        isSehaj = false
        playingRow = nil
        playingLineId = nil
        bookTitle = nil
        timingLoader = nil
        updateRemoteCommands()
        updateNowPlaying()
    }

    /// Move to another bani in the playlist and start it from the top.
    private func jump(to newIndex: Int, at seconds: Double = 0) {
        guard items.indices.contains(newIndex), newIndex != index else { return }
        saveNow()
        let wasPlaying = isPlaying
        index = newIndex
        finished = false
        startsOver = false
        jumps += 1
        restartStallTimer()
        downloadsDue = true
        guard makeItems(at: seconds) else { return }
        if wasPlaying { downloadAhead() }
        updateRemoteCommands()
        updateNowPlaying()
        if wasPlaying { play() } else { saveNow() }
    }

    func play() {
        guard now != nil else { return }
        if startsOver {
            startsOver = false
            index = 0
            jumps += 1              // the screen goes to the first bani or page, even with Follow off
            restartStallTimer()
            guard makeItems(at: 0) else { return }
            downloadsDue = true
            updateRemoteCommands()
        }
        if problem != nil || player.currentItem?.status == .failed || player.currentItem == nil {
            guard !items.isEmpty, makeItems(at: time) else { return }
        }
        finished = false
        if downloadsDue { downloadAhead() }
        try? AVAudioSession.sharedInstance().setActive(true)
        player.defaultRate = speed      // play() starts at defaultRate, so the speed survives a pause (spec 3.5)
        player.play()
        isPlaying = true
        updateNowPlaying()
    }

    /// Something was chosen after a set or book ended: its last bani opened on its own or by name, a family voice
    /// being recorded, a lesson. Play stays with what's loaded instead of starting the set again.
    func keepPlace() { startsOver = false }

    func pause() {
        player.pause()
        isPlaying = false
        saveNow()
        updateNowPlaying()
    }

    func toggle() {
        isPlaying ? pause() : play()
    }

    func skip(_ seconds: Double) {
        seek(to: time + seconds)
    }

    /// Next line; at a bani's last line in a set, the next bani (spec 3.3).
    func nextLine() {
        if let start = PlaybackLogic.nextLineStart(after: time, in: entries) {
            seek(to: start)
        } else if hasNextBani {
            jump(to: index + 1)
        }
    }

    /// Back to the start of this line, or the line before; at a bani's first line in a set, the bani before.
    func previousLine() {
        if let start = PlaybackLogic.previousLineStart(before: time, in: entries) {
            seek(to: start)
        } else if hasPreviousBani {
            // In a set, the bani before from its top. In a book, the line before: the previous
            // recording's last lit line, not the start of what may be an hour-long part (review, finding 4).
            if isBook {
                fillEntries(index - 1)
                jump(to: index - 1, at: items[index - 1].entries.last { $0.passed }?.start ?? 0)
            } else {
                jump(to: index - 1)
            }
        } else {
            seek(to: 0)
        }
    }

    /// Next and Previous on headphones and in the car. Nothing while a family recording or a lesson is open.
    func nextBani() { if hasNextBani, !isHeld { jump(to: index + 1) } }
    func previousBani() { if hasPreviousBani, !isHeld { jump(to: index - 1) } }

    /// Add a family voice or a lesson is open over a bani. A set's screen stays on that bani until it closes: moving
    /// on would close it, and a recording that can't be made again would go with it (Nikhil, Dec 28).
    private(set) var isHeld = false
    @ObservationIgnored private var holders: Set<UUID> = []
    func hold(_ on: Bool, by id: UUID) {
        if on { holders.insert(id) } else { holders.remove(id) }
        guard isHeld == holders.isEmpty else { return }
        isHeld = !holders.isEmpty
        updateRemoteCommands()
    }

    func seek(to seconds: Double) {
        startsOver = false
        let target = max(0, duration > 0 ? min(seconds, duration) : seconds)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        setTime(target)
        updateNowPlaying()
    }

    /// Play from a row of the bani (tap-to-play, spec 3.3), or the next row the recording times.
    /// False when nothing from there on is timed.
    @discardableResult
    func playRow(_ row: Int) -> Bool {
        guard let start = PlaybackLogic.startTime(fromRow: row, in: entries) else { return false }
        seek(to: start)
        if !isPlaying { play() }
        return true
    }

    /// Save the place now (the app calls this when it goes to the background).
    func saveNow() {
        guard let now, !finished, !isShabadRecording else { return }
        // Before a book recording's first line, keep its first line, so the place always says where in
        // the book it is (step 8 review, finding 1).
        let entry = currentEntry.map { entries[$0] } ?? (isBook ? entries.first : nil)
        let place = Place(track: now.track.track, seconds: time, lineId: entry?.lineId, row: entry?.row)
        if !isBook {
            places.save(place, forBani: now.baniId)
            lastBani = now.baniId
        }
        if let setKey {
            places.save(SetPlace(index: index, baniId: now.baniId, place: place), forSet: setKey)
            if isSehaj { places.save(SetPlace(index: index, baniId: now.baniId, place: place), forSet: PlaybackLogic.sehajKey(bookKey: setKey)) }
        }
        places.markLastSet(setKey)
        lastSaved = Date()
        lastSet = setKey
    }

    private func setTime(_ seconds: Double) {
        time = seconds
        currentEntry = PlaybackLogic.entryIndex(at: seconds, in: entries)
        let row = PlaybackLogic.litRow(at: seconds, in: entries)
        if row != litRow { litRow = row }
        let line = currentEntry.flatMap { entries[$0].passed ? entries[$0].lineId : nil }
        if line != litLineId { litLineId = line }
        let word = currentEntry.flatMap { i in
            PlaybackLogic.wordIndex(at: seconds, in: entries[i]).map { PlaybackLogic.LitWord(index: $0, count: entries[i].wordStarts.count) }
        }
        if word != litWord { litWord = word }
        let playing = currentEntry.map { entries[$0] }
        if playing?.row != playingRow { playingRow = playing?.row }
        if playing?.lineId != playingLineId { playingLineId = playing?.lineId }
        if isBook {
            let title = (currentEntry.map { entries[$0] } ?? entries.first).flatMap { lineTitle?($0.lineId) }
            if let title, title != bookTitle {
                bookTitle = title
                updateNowPlaying()
            }
        }
    }

    // MARK: Observing the player

    private func observePlayer() {
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] t in
            MainActor.assumeIsolated { self?.tick(t.seconds) }
        }
        statusObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let waiting = player.timeControlStatus == .waitingToPlayAtSpecifiedRate
            #if DEBUG
            let file = ((player.currentItem?.asset as? AVURLAsset)?.url.lastPathComponent) ?? "none"
            print("[AB] player \(["paused", "waiting", "playing"][player.timeControlStatus.rawValue]) item \(file) items \(player.items().count)")
            #endif
            Task { @MainActor in self?.isWaiting = waiting }
        }
    }

    private func observeItem(_ item: AVPlayerItem) {
        // .initial too: an item queued behind another may have failed before it became the one playing.
        // Each report counts only for the recording still playing: an old one's late news can't stop the new one.
        itemObservation = item.observe(\.status, options: [.initial, .new]) { [weak self, weak item] observed, _ in
            let failed = observed.status == .failed
            let seconds = observed.duration.seconds
            Task { @MainActor in
                guard let self, let item, item === self.currentItem else { return }
                if failed {
                    self.streamFailed()
                } else if seconds.isFinite, seconds > 0 {
                    self.duration = seconds
                    self.updateNowPlaying()
                }
            }
        }
        itemObservers.forEach(NotificationCenter.default.removeObserver)
        itemObservers = [
            NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self, weak item] _ in
                MainActor.assumeIsolated {
                    guard let self, let item, item === self.currentItem else { return }
                    self.itemEnded()
                }
            },
            // The connection dropped mid-play.
            NotificationCenter.default.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main) { [weak self, weak item] _ in
                MainActor.assumeIsolated {
                    guard let self, let item, item === self.currentItem else { return }
                    self.streamFailed()
                }
            },
        ]
    }

    /// The recording couldn't load or the connection dropped. Stop the queue too, or AVQueuePlayer
    /// moves on and plays the next bani behind the message (step 6 review, finding 1). Play rebuilds it.
    private func streamFailed() {
        #if DEBUG
        print("[AB] stream failed at \(time) in bani \(now?.baniId ?? 0)")
        #endif
        player.pause()
        player.removeAllItems()
        currentItem = nil
        queuedItem = nil
        isPlaying = false
        problem = String(localized: "The recording couldn't play. Check your internet connection. Then tap Play to try again.")
        saveNow()
        updateNowPlaying()
    }

    private func tick(_ seconds: Double) {
        // Only the clock of our own recording: between AVQueuePlayer moving on and the end notification,
        // or after a failure, the player's clock belongs to another item.
        guard seconds.isFinite, now != nil, !finished, let item = player.currentItem, item === currentItem else { return }
        setTime(seconds)
        if isPlaying, Date().timeIntervalSince(lastSaved) >= 5 { saveNow() }
    }

    /// A recording ended. In a set the queue player is already on the next one: catch up with it.
    private func itemEnded() {
        if let now, !isBook, !isShabadRecording { places.clear(forBani: now.baniId) }    // a finished bani starts from the top next time
        guard index + 1 < items.count, let next = queuedItem else {
            reachedEnd()
            return
        }
        index += 1
        fillEntries(index)
        let wasStream = (next.asset as? AVURLAsset)?.url.isFileURL == false
        if next.status == .failed || (wasStream && downloads.localURL(for: items[index].track) != nil) {
            // The next bani failed while it waited, or its file has landed since it was queued (so it
            // plays offline): give it a fresh item (step 6 review, finding 2).
            guard makeItems(at: 0) else { return }
            if isPlaying { play() }
        } else {
            currentItem = next
            queuedItem = nil
            observeItem(next)
            enqueueNext()
            duration = items[index].track.duration ?? 0
            setTime(0)
        }
        saveNow()
        downloadAhead()
        updateRemoteCommands()
        updateNowPlaying()
    }

    private func reachedEnd() {
        player.pause()      // the queue is empty, but AVQueuePlayer keeps its rate (re-review, finding 1)
        isPlaying = false
        finished = true
        startsOver = items.count > 1
        wasPlayingBeforeInterruption = false        // a call at the last moment doesn't start the set again after it
        currentItem = nil
        queuedItem = nil
        if let setKey {
            places.clear(forSet: setKey)
            if isSehaj { places.clear(forSet: PlaybackLogic.sehajKey(bookKey: setKey)) }     // the whole book read
        }
        lastBani = places.lastBani
        lastSet = places.lastSet
        setTime(0)
        updateNowPlaying()
    }

    // MARK: Calls, Siri and headphones (spec 3.3)

    private func observeSession() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let options = AVAudioSession.InterruptionOptions(rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            MainActor.assumeIsolated {
                guard let self, let type else { return }
                switch type {
                case .began:
                    self.wasPlayingBeforeInterruption = self.isPlaying
                    self.isPlaying = false
                    self.saveNow()
                    self.updateNowPlaying()
                case .ended:
                    // Resume only when iOS says so, and only what was playing when the call came in.
                    if options.contains(.shouldResume) && self.wasPlayingBeforeInterruption { self.play() }
                    self.wasPlayingBeforeInterruption = false
                @unknown default:
                    break
                }
            }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            MainActor.assumeIsolated {
                if reason == .oldDeviceUnavailable { self?.pause() }      // headphones out: stop, don't blare
            }
        }
    }

    // MARK: Lock screen and Control Center (spec 5)

    private func configureRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in Task { @MainActor in self?.play() }; return .success }
        c.pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.pause() }; return .success }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.toggle() }; return .success }
        c.skipBackwardCommand.preferredIntervals = [15]
        c.skipBackwardCommand.addTarget { [weak self] _ in Task { @MainActor in self?.skip(-15) }; return .success }
        c.skipForwardCommand.preferredIntervals = [15]
        c.skipForwardCommand.addTarget { [weak self] _ in Task { @MainActor in self?.skip(15) }; return .success }
        c.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let position = event.positionTime
            Task { @MainActor in self?.seek(to: position) }
            return .success
        }
        // In a set, next and previous track step between banis (spec 3.3). The lock screen most likely
        // shows the 15-second skips in their place, so these serve headphones and CarPlay (step 6 review,
        // finding 8; to check on a phone).
        c.nextTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.nextBani() }; return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.previousBani() }; return .success }
        updateRemoteCommands()
    }

    private func updateRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        // Not in a book: a headphone double press would skip a recording, up to an hour (review, finding 4).
        c.nextTrackCommand.isEnabled = hasNextBani && !isBook && !isHeld
        c.previousTrackCommand.isEnabled = hasPreviousBani && !isBook && !isHeld
    }

    /// The lock screen's title, voice, duration, position and rate. Set on every change of state, speed
    /// or buffering, so the elapsed time stays right (spec 3.5): iOS moves the clock between updates by
    /// the rate, which is 0 while paused or buffering.
    /// The app icon on the lock screen (breaker finding 13).
    private static let artwork: MPMediaItemArtwork? = UIImage(named: "NowPlayingArt").map { image in
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }

    private func updateNowPlaying() {
        guard let now else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: (isBook ? bookTitle : nil) ?? now.title,
            MPMediaItemPropertyArtist: localizedName(now.track.voice),
            MPMediaItemPropertyAlbumTitle: setName ?? "AmritBani",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: time,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying && !isWaiting ? Double(speed) : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(speed),
        ]
        if let artwork = Self.artwork { info[MPMediaItemPropertyArtwork] = artwork }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

/// A set's saved place: which of its banis, and the place in it.
nonisolated struct SetPlace: Codable, Equatable {
    let index: Int
    let baniId: Int
    let place: Place
}

/// Saved places, one per bani and one per set, plus which bani played last (for the home screen's Continue).
final class PlaceStore {
    private let defaults = UserDefaults.standard

    func place(forBani id: Int) -> Place? {
        defaults.data(forKey: "place.bani.\(id)").flatMap { try? JSONDecoder().decode(Place.self, from: $0) }
    }

    func save(_ place: Place, forBani id: Int) {
        defaults.set(try? JSONEncoder().encode(place), forKey: "place.bani.\(id)")
        defaults.set(id, forKey: "place.lastBani")
    }

    func clear(forBani id: Int) {
        defaults.removeObject(forKey: "place.bani.\(id)")
    }

    func place(forSet key: String) -> SetPlace? {
        defaults.data(forKey: "place.set.\(key)").flatMap { try? JSONDecoder().decode(SetPlace.self, from: $0) }
    }

    func save(_ place: SetPlace, forSet key: String) {
        defaults.set(try? JSONEncoder().encode(place), forKey: "place.set.\(key)")
    }

    func clear(forSet key: String) {
        defaults.removeObject(forKey: "place.set.\(key)")
    }

    func markLastSet(_ key: String?) {
        defaults.set(key, forKey: "place.lastSet")
    }

    /// The set played most recently, if the last thing played was in a set and its place is still saved.
    var lastSet: String? {
        guard let key = defaults.string(forKey: "place.lastSet") else { return nil }
        return place(forSet: key) != nil ? key : nil
    }

    /// The bani played most recently, if its place is still saved.
    var lastBani: Int? {
        let id = defaults.integer(forKey: "place.lastBani")
        return id > 0 && place(forBani: id) != nil ? id : nil
    }
}
