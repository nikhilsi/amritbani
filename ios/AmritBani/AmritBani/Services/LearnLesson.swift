import AVFoundation
import Foundation
import UIKit

/// One Learn lesson (#645, docs/learn-spec.md): line by line, the voice recites the line from its recording, the
/// learner recites it back through the microphone, and LearnScorer marks each word with the kirtan model's hearing.
/// Then a take from memory; a right one marks the line learned. The paath is paused when the lesson opens, kept
/// paused while it's open, and the audio session goes back to the player's when it closes (L6). A call, Siri,
/// leaving the app or the audio route changing ends a take and throws it away, as GitaVani's Learn does. The screen
/// stays on: the learner reads from it.
@MainActor
@Observable
final class LearnLesson {
    struct LessonLine: Identifiable {
        let row: Int
        let line: Line
        let start: Double
        let end: Double
        /// The spoken Roman words, which get the marks (L5).
        let words: [String]
        /// The spoken Gurmukhi words when there are as many, to name a word in a tip.
        let gurmukhiWords: [String]?
        var id: Int { row }

        /// The word to name in a tip: Gurmukhi when the counts match, else Roman.
        func name(_ k: Int) -> String { gurmukhiWords.map { $0[k] } ?? words[k] }
    }

    enum Phase: Equatable {
        case preparing
        /// Waiting for the learner: listen, then the microphone.
        case ready
        case playing
        case recording
        case scoring
        case scored
        case finished
        case denied
        case failed
    }

    let baniId: Int
    let lines: [LessonLine]
    private(set) var phase: Phase = .preparing
    private(set) var index: Int
    private(set) var memory = false
    private(set) var marks: [LearnScorer.Mark] = []
    private(set) var tip: LearnScorer.Tip?
    /// The take from memory was right: the line is learned.
    private(set) var learnedNow = false
    private(set) var notChecked: Set<Int> = []
    /// The microphone couldn't start for the last take.
    private(set) var startError = false

    var current: LessonLine? { lines.indices.contains(index) ? lines[index] : nil }

    @ObservationIgnored private let audioFile: URL
    @ObservationIgnored private let progress: LearnProgress
    @ObservationIgnored private weak var playback: PlaybackService?
    @ObservationIgnored private var model: KirtanModel?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var stopPlaying: Task<Void, Never>?
    @ObservationIgnored private var stopTake: Task<Void, Never>?
    @ObservationIgnored private var engine = AVAudioEngine()
    @ObservationIgnored private let ring = AudioRing(capacity: KirtanModel.windowSamples)
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var sessionOn = false
    @ObservationIgnored private var tapOn = false
    /// Not checked for each line, worked out once from the voice's own recitation.
    @ObservationIgnored private var notCheckedCache: [Int: Set<Int>] = [:]
    @ObservationIgnored private var arriving: Task<Void, Never>?
    @ObservationIgnored private var closed = false
    @ObservationIgnored private let awake = UUID()

    init(baniId: Int, lines: [LessonLine], startIndex: Int, audioFile: URL, progress: LearnProgress, playback: PlaybackService) {
        self.baniId = baniId
        self.lines = lines
        self.index = min(max(0, startIndex), max(0, lines.count - 1))
        self.audioFile = audioFile
        self.progress = progress
        self.playback = playback
    }

    // MARK: Opening and closing

    /// Loads the model and the recording, sets up the audio, and plays the first line. Closing meanwhile wins: each
    /// wait is followed by a check (review finding 5).
    func open(store: KirtanModelStore) async {
        guard await AVAudioApplication.requestRecordPermission() else {
            phase = .denied
            return
        }
        guard !closed else { return }
        playback?.pause()
        playback?.keepPlace()           // Play from AirPods mustn't move a finished set's screen from under the lesson
        do {
            let session = AVAudioSession.sharedInstance()
            sessionOn = true
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
            try session.setActive(true)
            let (m, v) = (store.compiledModel, store.vocabulary)
            do {
                model = try await Task.detached(priority: .userInitiated) { try KirtanModel(compiledModel: m, vocabulary: v) }.value
            } catch {
                store.remove()                                // a model that won't open is damaged: download it again
                throw error
            }
            guard !closed else { return }
            player = try AVAudioPlayer(contentsOf: audioFile)
            player?.prepareToPlay()
            ScreenAwake.set(true, for: awake)
            let center = NotificationCenter.default
            for name in [AVAudioSession.interruptionNotification, UIApplication.didEnterBackgroundNotification,
                         Notification.Name.AVAudioEngineConfigurationChange] {
                observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.interrupted() }
                })
            }
            // Headphones or AirPods taken out: only that route change, not the ones the lesson's own audio makes.
            observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
                let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
                guard reason == .oldDeviceUnavailable else { return }
                MainActor.assumeIsolated { self?.interrupted() }
            })
            watchPlayback()
            arrive()
        } catch {
            if !closed { phase = .failed }
        }
    }

    /// The paath started from the lock screen or AirPods during the lesson: it's paused again, and any take is
    /// thrown away, so the lesson never records the paath (review finding 3).
    private func watchPlayback() {
        withObservationTracking { _ = playback?.isPlaying } onChange: { [weak self] in
            guard let lesson = self else { return }
            Task { @MainActor in lesson.playbackChanged() }
        }
    }

    private func playbackChanged() {
        guard !closed else { return }
        if playback?.isPlaying == true {
            playback?.pause()
            interrupted()
        }
        watchPlayback()
    }

    func close() {
        closed = true
        arriving?.cancel()
        ScreenAwake.set(false, for: awake)
        stopPlaying?.cancel()
        stopTake?.cancel()
        player?.stop()
        player = nil
        endTap()
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        model = nil
        guard sessionOn else { return }
        sessionOn = false
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        if playback?.isPlaying != true { try? session.setActive(false, options: .notifyOthersOnDeactivation) }
    }

    // MARK: Line by line

    /// On a new line: work out which words can't be checked, then the voice recites it. A newer line, or closing,
    /// cancels this one (review finding 2).
    private func arrive() {
        guard let line = current else { return }
        arriving?.cancel()
        phase = .preparing
        marks = []
        tip = nil
        learnedNow = false
        startError = false
        arriving = Task { [weak self] in
            guard let self else { return }
            let words = await self.notCheckedWords(line)
            guard !Task.isCancelled, !self.closed, self.current?.row == line.row else { return }
            self.notChecked = words
            self.phase = .ready
            if UIApplication.shared.applicationState != .background { self.hear() }
        }
    }

    private func notCheckedWords(_ line: LessonLine) async -> Set<Int> {
        if let cached = notCheckedCache[line.row] { return cached }
        guard let model else { return [] }
        let (file, start, end, words) = (audioFile, line.start, line.end, line.words)
        let result = await Task.detached(priority: .userInitiated) { () -> Set<Int> in
            guard let samples = try? AudioClip.samples(file, from: start, to: end), let heard = try? model.words(samples) else { return [] }
            return LearnScorer.notChecked(words, reference: heard)
        }.value
        notCheckedCache[line.row] = result
        return result
    }

    /// The voice recites the line.
    func hear() {
        guard let line = current, let player, phase == .ready || phase == .scored else { return }
        let was = phase
        player.currentTime = line.start
        player.play()
        phase = .playing
        stopPlaying?.cancel()
        stopPlaying = Task { [weak self] in
            try? await Task.sleep(for: .seconds(line.end - line.start + 0.15))
            guard let self, !Task.isCancelled, self.phase == .playing else { return }
            self.player?.pause()
            self.phase = was == .scored ? .scored : .ready
        }
    }

    /// The microphone: starts a take, or ends one and scores it.
    func toggleTake() {
        if phase == .recording {
            finishTake()
        } else if phase == .ready || phase == .scored || phase == .playing {
            startTake()
        }
    }

    private func startTake() {
        guard let line = current else { return }
        stopPlaying?.cancel()
        player?.pause()
        marks = []
        tip = nil
        learnedNow = false
        startError = false
        do {
            try beginTap()
            // The place counts once the line is recited, not when it's only shown (review finding 6).
            progress.reached(bani: baniId, row: line.row)
            phase = .recording
            // It also stops on its own: twice the line's length plus a few seconds.
            let limit = min(29, 2 * (line.end - line.start) + 3)
            stopTake?.cancel()
            stopTake = Task { [weak self] in
                try? await Task.sleep(for: .seconds(limit))
                guard let self, !Task.isCancelled, self.phase == .recording else { return }
                self.finishTake()
            }
        } catch {
            // The microphone wouldn't start this time: say so, and let the learner try again.
            endTap()
            startError = true
            phase = .ready
        }
    }

    private func finishTake() {
        guard let line = current, let model else { return }
        stopTake?.cancel()
        endTap()
        let samples = ring.snapshot()
        phase = .scoring
        let (words, unchecked, fromMemory) = (line.words, notChecked, memory)
        Task {
            let (result, heardText) = await Task.detached(priority: .userInitiated) { () -> ((marks: [LearnScorer.Mark], tip: LearnScorer.Tip), [String]) in
                let heard = (try? model.words(samples)) ?? []
                return (LearnScorer.score(words, heard: heard, notChecked: unchecked), heard.map(\.text))
            }.value
            #if DEBUG
            // Test aid for the phone round (L7): each take's words, what was heard and the marks, to tune the bar on
            // Nikhil's own voice. Test builds only; Application Support/learn-takes.jsonl, pulled with devicectl.
            DebugLog.append("learn-takes.jsonl", ["row": line.row, "memory": fromMemory, "words": words, "heard": heardText,
                                                  "notChecked": unchecked.sorted(), "marks": result.marks.map { "\($0)" },
                                                  "tip": "\(result.tip)", "seconds": Double(samples.count) / Double(KirtanModel.sampleRate)])
            #endif
            guard phase == .scoring, current?.row == line.row else { return }
            marks = result.marks
            tip = result.tip
            if fromMemory, result.tip == .allRight {
                learnedNow = true
                progress.learned(bani: baniId, row: line.row)
            }
            phase = .scored
        }
    }

    func tryAgain() {
        guard phase == .scored else { return }
        marks = []
        tip = nil
        learnedNow = false
        phase = .ready
    }

    func fromMemory() {
        guard phase == .scored || phase == .ready else { return }
        memory = true
        marks = []
        tip = nil
        learnedNow = false
        phase = .ready
    }

    func next() {
        guard phase != .preparing, phase != .scoring, phase != .recording else { return }
        stopPlaying?.cancel()
        stopTake?.cancel()
        player?.pause()
        endTap()
        memory = false
        guard index + 1 < lines.count else {
            phase = .finished
            return
        }
        marks = []
        index += 1
        arrive()
    }

    /// A call, Siri or leaving the app: the take is thrown away and the line waits again.
    private func interrupted() {
        stopPlaying?.cancel()
        stopTake?.cancel()
        player?.pause()
        if phase == .recording || phase == .playing {
            endTap()
            marks = []
            tip = nil
            phase = .ready
        }
    }

    // MARK: The microphone

    private func beginTap() throws {
        // A new engine for each take: the old one can still have the microphone's format from before EarPods went in, and
        // a tap in the wrong format closes the app (LiveMicrophone does the same).
        engine = AVAudioEngine()
        let input = engine.inputNode
        let inFormat = input.outputFormat(forBus: 0)
        guard inFormat.sampleRate > 0,
              let outFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(KirtanModel.sampleRate), channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: inFormat, to: outFormat) else { throw CocoaError(.featureUnsupported) }
        ring.clear()
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 4096, format: inFormat,
                         block: Self.tap(converter: converter, outFormat: outFormat, ring: ring, ratio: outFormat.sampleRate / inFormat.sampleRate))
        engine.prepare()
        try engine.start()
        tapOn = true
    }

    private func endTap() {
        guard tapOn else { return }
        tapOn = false
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }

    /// The microphone's callback, on iOS's audio thread: each buffer to 16 kHz mono, into the ring.
    nonisolated private static func tap(converter: AVAudioConverter, outFormat: AVAudioFormat, ring: AudioRing, ratio: Double) -> AVAudioNodeTapBlock {
        { buffer, _ in
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 16
            guard let out = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: capacity) else { return }
            var given = false
            var error: NSError?
            converter.convert(to: out, error: &error) { _, status in
                if given {
                    status.pointee = .noDataNow
                    return nil
                }
                given = true
                status.pointee = .haveData
                return buffer
            }
            guard error == nil, let channel = out.floatChannelData?[0] else { return }
            ring.append(UnsafeBufferPointer(start: channel, count: Int(out.frameLength)))
        }
    }
}
