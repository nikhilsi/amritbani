import AVFoundation
import Foundation
import os
import UIKit

/// Listen (#689, docs/listen-spec.md): hears kirtan through the microphone and keeps the three most likely
/// shabads. The microphone feeds a rolling 30 seconds of 16 kHz audio. Every 5 seconds, from 10 seconds on,
/// the last 30 seconds go through the kirtan model and the search off the main thread. It stops on its own
/// after 2 minutes. Nothing leaves the phone. The listener always taps a shabad to open it (S1): this only
/// offers them.
@MainActor
@Observable
final class KirtanListener {
    enum Phase: Equatable {
        case idle
        /// Loading the model and the search, and asking for the microphone.
        case preparing
        case listening
        /// Stopped, by the listener or after the two minutes.
        case finished
        case denied
        case failed(String)
    }

    static let step: Double = 5
    static let firstLook: Double = 10
    static let longest: Double = 120

    private(set) var phase: Phase = .idle
    /// The three most likely shabads, best first, from the latest look that heard something.
    private(set) var results: [KirtanSearch.Result] = []
    /// Seconds since listening started.
    private(set) var heard: Double = 0
    /// A look has finished, so an empty list means nothing stood out, not that no look was taken yet.
    private(set) var looked = false
    /// Whether any look in this listen had a likely shabad, so "No shabad stood out" isn't said after one did.
    private(set) var wasLikely = false
    /// The first result when it leads the second clearly: the "likely" one (spec, README part 4).
    var likely: KirtanSearch.Result? { KirtanSearch.lead(results) > KirtanSearch.likelyLead ? results.first : nil }

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let ring = AudioRing(capacity: KirtanModel.windowSamples)
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    /// The current start, so a start that's waiting when the listener stops (or starts again) gives up
    /// (review finding 2).
    @ObservationIgnored private var attempt: UUID?
    /// Whether this listener turned the microphone and the audio session on, so stopping only undoes what it
    /// did (review finding 1).
    @ObservationIgnored private var microphoneOn = false
    @ObservationIgnored private weak var playback: PlaybackService?
    #if DEBUG
    @ObservationIgnored private var feeder: Task<Void, Never>?
    /// Test aid: launch with "-ABListenFile <path to a 16 kHz mono WAV>" to hear that file at its own pace
    /// instead of the microphone, so the Simulator can be checked without sound on the Mac.
    private var testFile: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-ABListenFile"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    #endif

    /// Starts listening. The model must be on the phone (KirtanModelStore.state == .ready).
    func start(store: KirtanModelStore, data: DataService, playback: PlaybackService) async {
        guard phase != .preparing, phase != .listening else { return }
        let me = UUID()
        attempt = me
        phase = .preparing
        results = []
        heard = 0
        looked = false
        wasLikely = false
        self.playback = playback
        var needsMicrophone = true
        #if DEBUG
        needsMicrophone = testFile == nil
        #endif
        if needsMicrophone, !(await AVAudioApplication.requestRecordPermission()) {
            guard attempt == me else { return }
            phase = .denied
            return
        }
        guard attempt == me else { return }
        do {
            // The model and the search are loaded for each listen and let go when it ends (review finding 3).
            let (m, v) = (store.compiledModel, store.vocabulary)
            let model: KirtanModel
            do {
                model = try await Task.detached(priority: .userInitiated) { try KirtanModel(compiledModel: m, vocabulary: v) }.value
            } catch {
                // A model that won't open is damaged: remove it, so the next try downloads it again.
                store.remove()
                throw error
            }
            guard attempt == me else { return }
            guard let search = await data.kirtanSearch() else { throw CocoaError(.fileReadCorruptFile) }
            guard attempt == me else { return }
            // Left the app while this was loading: nothing more happens. From here to the observers in
            // startMicrophone there's no wait, so leaving later is caught there (re-review finding 1).
            guard UIApplication.shared.applicationState != .background else {
                stop()
                return
            }
            playback.pause()
            #if DEBUG
            if let testFile { try startFile(testFile) } else { try startMicrophone() }
            #else
            try startMicrophone()
            #endif
            phase = .listening
            runLoop(model: model, search: search)
        } catch {
            guard attempt == me else { return }
            stopMicrophone()
            phase = .failed(error.localizedDescription)
        }
    }

    /// Stops listening and gives the audio back to the player. The loop ends, which lets go of the model and
    /// the search.
    func stop() {
        attempt = nil
        loop?.cancel()
        loop = nil
        stopMicrophone()
        if phase == .listening || phase == .preparing { phase = .finished }
    }

    /// Paath started from the lock screen, Control Center or AirPods while listening: listening gives way, so
    /// the paath isn't left "playing" silently under the microphone (review finding 4).
    private func watchPlayback() {
        withObservationTracking { _ = playback?.isPlaying } onChange: { [weak self] in
            guard let listener = self else { return }
            Task { @MainActor in listener.playbackChanged() }
        }
    }

    private func playbackChanged() {
        guard microphoneOn else { return }
        if playback?.isPlaying == true { stop() } else { watchPlayback() }
    }

    // MARK: The loop

    private func runLoop(model: KirtanModel, search: KirtanSearch) {
        let started = Date()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.step))
                guard let self, !Task.isCancelled, self.phase == .listening else { return }
                let elapsed = Date().timeIntervalSince(started)
                self.heard = elapsed
                guard elapsed >= Self.firstLook else { continue }
                let samples = self.ring.snapshot()
                let found = await Task.detached(priority: .userInitiated) { () -> [KirtanSearch.Result] in
                    guard let words = try? model.words(samples) else { return [] }
                    #if DEBUG
                    let peak = samples.map(abs).max() ?? 0
                    print("[AB] look \(Int(elapsed)) s: \(samples.count) samples, peak \(peak), words \(words.prefix(10).map(\.text).joined(separator: " "))")
                    #endif
                    return search.find(KirtanSearch.heardKeys(words.map(\.text)))
                }.value
                guard !Task.isCancelled, self.phase == .listening else { return }
                self.looked = true
                // A look that heard nothing (silence, applause, a pause between shabads) keeps the last
                // results instead of emptying the list (review finding 7).
                if !found.isEmpty {
                    self.results = found
                    if self.likely != nil { self.wasLikely = true }
                }
                if elapsed >= Self.longest {
                    self.stop()
                    return
                }
            }
        }
    }

    // MARK: The microphone

    private func startMicrophone() throws {
        let session = AVAudioSession.sharedInstance()
        microphoneOn = true                      // from here, stopping puts the session back
        // Measurement mode: no voice processing, so the singing and the instruments come through as they are.
        try session.setCategory(.record, mode: .measurement)
        try session.setActive(true)
        let input = engine.inputNode
        let inFormat = input.outputFormat(forBus: 0)
        guard inFormat.sampleRate > 0,
              let outFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(KirtanModel.sampleRate),
                                            channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: inFormat, to: outFormat) else {
            throw CocoaError(.featureUnsupported)
        }
        ring.clear()
        input.removeTap(onBus: 0)                // never two taps on one bus: AVAudioEngine stops the app for it
        input.installTap(onBus: 0, bufferSize: 4096, format: inFormat,
                         block: Self.tap(converter: converter, outFormat: outFormat, ring: ring,
                                         ratio: outFormat.sampleRate / inFormat.sampleRate))
        engine.prepare()
        try engine.start()
        let center = NotificationCenter.default
        // Listening ends on a call or Siri; on the audio route changing under the engine (plugging in EarPods),
        // rather than searching the same frozen 30 seconds; and when the app is left, so the microphone
        // never stays on behind the listener's back (review finding 4).
        for name in [AVAudioSession.interruptionNotification, Notification.Name.AVAudioEngineConfigurationChange,
                     UIApplication.didEnterBackgroundNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.stop() }
            })
        }
        watchPlayback()
    }

    /// The microphone's callback, made outside the main actor: iOS calls it on its audio thread. It converts
    /// each buffer to 16 kHz mono and adds it to the ring.
    nonisolated private static func tap(converter: AVAudioConverter, outFormat: AVAudioFormat, ring: AudioRing,
                                        ratio: Double) -> AVAudioNodeTapBlock {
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

    #if DEBUG
    private func startFile(_ path: String) throws {
        let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try file.read(into: buffer)
        let samples = Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
        ring.clear()
        let ring = self.ring
        feeder = Task.detached {
            let chunk = KirtanModel.sampleRate / 10
            var i = 0
            while i < samples.count, !Task.isCancelled {
                let end = min(samples.count, i + chunk)
                samples[i..<end].withUnsafeBufferPointer { ring.append($0) }
                i = end
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }
    #endif

    /// Undoes only what startMicrophone did. The player's own setting comes back; the session is turned off
    /// only when nothing is playing, so paath started from the lock screen or AirPods keeps going.
    private func stopMicrophone() {
        #if DEBUG
        feeder?.cancel()
        feeder = nil
        #endif
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        guard microphoneOn else { return }
        microphoneOn = false
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)     // PlaybackService's setting, set once at launch
        if playback?.isPlaying != true {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

/// The last `capacity` samples heard, shared between the audio thread and the loop. A circular buffer, so the
/// audio thread only writes the new samples. Not tied to the main actor: the audio thread calls it.
nonisolated final class AudioRing: @unchecked Sendable {
    private struct State {
        var buffer: [Float]
        var next = 0          // where the next sample goes
        var filled = 0
    }

    private let capacity: Int
    private let lock: OSAllocatedUnfairLock<State>

    init(capacity: Int) {
        self.capacity = capacity
        lock = OSAllocatedUnfairLock(initialState: State(buffer: [Float](repeating: 0, count: capacity)))
    }

    func append(_ samples: UnsafeBufferPointer<Float>) {
        let cap = capacity
        lock.withLockUnchecked { st in              // the audio thread's buffer pointer isn't Sendable
            for x in samples {
                st.buffer[st.next] = x
                st.next = (st.next + 1) % cap
            }
            st.filled = min(cap, st.filled + samples.count)
        }
    }

    /// The samples held, oldest first.
    func snapshot() -> [Float] {
        let cap = capacity
        return lock.withLock { st in
            if st.filled < cap { return Array(st.buffer[0..<st.filled]) }
            return Array(st.buffer[st.next..<cap] + st.buffer[0..<st.next])
        }
    }

    func clear() {
        lock.withLock { st in
            st.next = 0
            st.filled = 0
        }
    }
}
