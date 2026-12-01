import AVFoundation
import Foundation
import os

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
    /// The three most likely shabads, best first, from the latest look.
    private(set) var results: [KirtanSearch.Result] = []
    /// Seconds since listening started.
    private(set) var heard: Double = 0
    /// The first result when it leads the second clearly: the "likely" one (spec, README part 4).
    var likely: KirtanSearch.Result? { KirtanSearch.lead(results) > KirtanSearch.likelyLead ? results.first : nil }

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let ring = AudioRing(capacity: KirtanModel.windowSamples)
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var model: KirtanModel?
    @ObservationIgnored private var interruption: NSObjectProtocol?

    /// Starts listening. The model must be on the phone (KirtanModelStore.state == .ready).
    func start(store: KirtanModelStore, data: DataService, playback: PlaybackService) async {
        guard phase != .preparing, phase != .listening else { return }
        phase = .preparing
        results = []
        heard = 0
        guard await AVAudioApplication.requestRecordPermission() else {
            phase = .denied
            return
        }
        playback.pause()
        do {
            if model == nil {
                let (m, v) = (store.compiledModel, store.vocabulary)
                model = try await Task.detached(priority: .userInitiated) { try KirtanModel(compiledModel: m, vocabulary: v) }.value
            }
            guard let search = await data.kirtanSearch(), let model else { throw CocoaError(.fileReadCorruptFile) }
            try startMicrophone()
            phase = .listening
            runLoop(model: model, search: search)
        } catch {
            stopMicrophone()
            phase = .failed(error.localizedDescription)
        }
    }

    /// Stops listening and gives the audio back to the player.
    func stop() {
        loop?.cancel()
        loop = nil
        stopMicrophone()
        if phase == .listening || phase == .preparing { phase = .finished }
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
                    return search.find(KirtanSearch.heardKeys(words.map(\.text)))
                }.value
                guard !Task.isCancelled, self.phase == .listening else { return }
                self.results = found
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
        let ring = self.ring
        let ratio = outFormat.sampleRate / inFormat.sampleRate
        input.installTap(onBus: 0, bufferSize: 4096, format: inFormat) { buffer, _ in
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
        engine.prepare()
        try engine.start()
        interruption = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
                                                              object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }                     // a call or Siri ends listening
        }
    }

    private func stopMicrophone() {
        if let interruption { NotificationCenter.default.removeObserver(interruption) }
        interruption = nil
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        // Back to the player's own setting (PlaybackService sets it once at launch).
        try? session.setCategory(.playback, mode: .spokenAudio)
    }
}

/// The last `capacity` samples heard, shared between the audio thread and the loop. A circular buffer, so the
/// audio thread only writes the new samples.
final class AudioRing: @unchecked Sendable {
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
        lock.withLock { st in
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
