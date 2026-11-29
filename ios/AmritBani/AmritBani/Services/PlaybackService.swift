import AVFoundation
import MediaPlayer

/// Plays one recording at a time with its line timings (spec 3.3, 3.5, 5). The lit row follows the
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

    private(set) var now: NowPlaying?
    private(set) var entries: [TimingEntry] = []
    private(set) var isPlaying = false
    /// The stream is buffering.
    private(set) var isWaiting = false {
        didSet { if isWaiting != oldValue { updateNowPlaying() } }
    }
    private(set) var time: Double = 0
    private(set) var duration: Double = 0
    /// The bani row lit now, or nil (before the first line, or on a line whose timing failed its check).
    private(set) var litRow: Int?
    /// A plain sentence when the recording can't play. The next Play tries again.
    private(set) var problem: String?
    /// The bani played most recently, for the home screen's Continue (spec 3.4).
    private(set) var lastBani: Int?

    var speed: Float {
        didSet {
            UserDefaults.standard.set(speed, forKey: "playbackSpeed")
            player.defaultRate = speed
            if isPlaying { player.rate = speed }
            updateNowPlaying()
        }
    }

    let places = PlaceStore()

    private let player = AVPlayer()
    private var baseURL = ""
    private var currentEntry: Int?
    /// The recording reached its end. Its place was cleared, and nothing is saved until it plays again.
    private var finished = false
    private var wasPlayingBeforeInterruption = false
    private var timeObserver: Any?
    private var statusObservation: NSKeyValueObservation?
    private var itemObservation: NSKeyValueObservation?
    private var itemObservers: [NSObjectProtocol] = []
    private var lastSaved = Date.distantPast

    init() {
        let saved = UserDefaults.standard.float(forKey: "playbackSpeed")
        speed = PlaybackLogic.speeds.contains(saved) ? saved : 1
        player.defaultRate = speed
        player.automaticallyWaitsToMinimizeStalling = true
        lastBani = places.lastBani
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        observePlayer()
        observeSession()
        configureRemoteCommands()
    }

    // MARK: Loading and controls

    /// Load a recording, start at `startAt` seconds, and play when asked.
    func load(track: AudioTrack, baseURL: String, timing: [TimingEntry], baniId: Int, title: String,
              startAt: Double, autoplay: Bool) {
        saveNow()
        self.baseURL = baseURL
        now = NowPlaying(track: track, baniId: baniId, title: title)
        entries = timing
        duration = track.duration ?? 0
        finished = false
        guard makeItem(at: startAt) else { return }
        updateNowPlaying()
        if autoplay { play() }
    }

    /// A fresh player item at `seconds`. Also how a failed stream is retried: a failed AVPlayerItem
    /// can't play again.
    @discardableResult
    private func makeItem(at seconds: Double) -> Bool {
        guard let now, let url = now.track.url(base: baseURL) else {
            problem = "This recording's address is missing."
            return false
        }
        problem = nil
        let item = AVPlayerItem(url: url)
        item.audioTimePitchAlgorithm = .timeDomain      // natural pitch at 0.25x to 2x (spec 3.5)
        player.replaceCurrentItem(with: item)
        observeItem(item)
        setTime(max(0, seconds))
        if time > 0 {
            player.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        }
        return true
    }

    func play() {
        guard now != nil else { return }
        if problem != nil || player.currentItem?.status == .failed {
            guard makeItem(at: time) else { return }
        }
        finished = false
        try? AVAudioSession.sharedInstance().setActive(true)
        player.defaultRate = speed      // play() starts at defaultRate, so the speed survives a pause (spec 3.5)
        player.play()
        isPlaying = true
        updateNowPlaying()
    }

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

    func seek(to seconds: Double) {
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
        guard let now, !finished else { return }
        let entry = currentEntry.map { entries[$0] }
        places.save(Place(track: now.track.track, seconds: time, lineId: entry?.lineId, row: entry?.row), forBani: now.baniId)
        lastSaved = Date()
        lastBani = now.baniId
    }

    private func setTime(_ seconds: Double) {
        time = seconds
        currentEntry = PlaybackLogic.entryIndex(at: seconds, in: entries)
        let row = PlaybackLogic.litRow(at: seconds, in: entries)
        if row != litRow { litRow = row }
    }

    // MARK: Observing the player

    private func observePlayer() {
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] t in
            MainActor.assumeIsolated { self?.tick(t.seconds) }
        }
        statusObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let waiting = player.timeControlStatus == .waitingToPlayAtSpecifiedRate
            Task { @MainActor in self?.isWaiting = waiting }
        }
    }

    private func observeItem(_ item: AVPlayerItem) {
        itemObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            let failed = item.status == .failed
            let seconds = item.duration.seconds
            Task { @MainActor in
                guard let self else { return }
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
            NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.reachedEnd() }
            },
            // The connection dropped mid-play.
            NotificationCenter.default.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.streamFailed() }
            },
        ]
    }

    private func streamFailed() {
        isPlaying = false
        problem = "The recording couldn't play. Check your internet connection and tap Play to try again."
        saveNow()
        updateNowPlaying()
    }

    private func tick(_ seconds: Double) {
        guard seconds.isFinite, now != nil, !finished else { return }
        setTime(seconds)
        if isPlaying, Date().timeIntervalSince(lastSaved) >= 5 { saveNow() }
    }

    private func reachedEnd() {
        isPlaying = false
        finished = true
        if let now { places.clear(forBani: now.baniId) }    // a finished bani starts from the top next time
        lastBani = places.lastBani
        player.seek(to: .zero)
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
        c.nextTrackCommand.isEnabled = false
        c.previousTrackCommand.isEnabled = false
    }

    /// The lock screen's title, voice, duration, position and rate. Set on every change of state, speed
    /// or buffering, so the elapsed time stays right (spec 3.5): iOS moves the clock between updates by
    /// the rate, which is 0 while paused or buffering.
    private func updateNowPlaying() {
        guard let now else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: now.title,
            MPMediaItemPropertyArtist: now.track.voice,
            MPMediaItemPropertyAlbumTitle: "AmritBani",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: time,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying && !isWaiting ? Double(speed) : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(speed),
        ]
    }
}

/// Saved places, one per bani, plus which bani played last (for the home screen's Continue).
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

    /// The bani played most recently, if its place is still saved.
    var lastBani: Int? {
        let id = defaults.integer(forKey: "place.lastBani")
        return id > 0 && place(forBani: id) != nil ? id : nil
    }
}
