import AVFoundation
import Foundation
import os

/// The microphone, on, for Find by listening and for a recording that carries on from it (#804,
/// docs/record-shabad-spec.md R5). It keeps the last 30 seconds twice: at 16 kHz for the kirtan model, and as it came
/// for a recording. `record(to:)` writes those 30 seconds first and goes on with what comes next from the same
/// microphone, so the singing heard before Record was tapped is in the recording, with no gap where the two meet.
/// A recording started from a page uses it too, from nothing kept.
///
/// iOS hands over the sound on its own thread; everything it touches is behind one lock.
nonisolated final class LiveMicrophone: @unchecked Sendable {
    /// Seconds kept from before the recording.
    static let kept = 30.0

    /// The last 30 seconds at 16 kHz, for the model.
    let heard = AudioRing(capacity: KirtanModel.windowSamples)
    private var engine = AVAudioEngine()
    private let lock = NSLock()
    /// The sound as it came: mono, at the microphone's own rate.
    private var before: AudioRing?
    private var writer: Writer?
    private var isPaused = false

    private(set) var url: URL?

    /// Turns the microphone on. The audio session is the caller's.
    func start() throws {
        try installTap()
        engine.prepare()
        try engine.start()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        lock.withLock {
            writer = nil                            // closes the file
            before = nil
        }
    }

    // MARK: Recording

    /// Starts a recording with the seconds kept so far. `raised` brings it up to the level of a recording started from a
    /// page, for a microphone that was on in measurement mode.
    func record(to url: URL, raised: Bool) throws {
        try lock.withLock {
            guard let before else { throw CocoaError(.featureUnsupported) }
            let kept = before.snapshot()
            let w = try Writer(url: url, rate: before.rate, level: RecordingLevel(heard: raised ? kept : [], rate: before.rate))
            w.write(kept)
            before.clear()
            writer = w
        }
        self.url = url
    }

    /// The sound can't be written any more: the phone is full.
    var hasFailed: Bool { lock.withLock { writer?.hasFailed ?? false } }

    var isRunning: Bool { engine.isRunning }

    /// Seconds in the recording, those kept from before included.
    var seconds: Double { lock.withLock { writer?.seconds ?? 0 } }

    func pause() {
        lock.withLock { isPaused = true }
        engine.pause()
    }

    /// Goes on with the recording after a pause, a call, or the microphone changing under it (EarPods plugged in,
    /// which can change its rate). False when it can't be turned on.
    func resume() -> Bool {
        #if DEBUG
        if isFile {
            lock.withLock { isPaused = false }
            return true
        }
        #endif
        do {
            // A new engine, which asks for the microphone's format afresh: the old one can still have the format from
            // before EarPods went in, and a tap in the wrong format closes the app (#804 review, finding 7).
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            engine = AVAudioEngine()
            try installTap()
            engine.prepare()
            try engine.start()
            lock.withLock { isPaused = false }
            return true
        } catch {
            return false
        }
    }

    // MARK: The sound

    private func installTap() throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, let toModel = Converter(from: format, rate: Double(KirtanModel.sampleRate)),
              let mono = Converter(from: format, rate: format.sampleRate) else { throw CocoaError(.featureUnsupported) }
        lock.withLock {
            before = AudioRing(capacity: Int(Self.kept * format.sampleRate), rate: format.sampleRate)
            writer?.takes(rate: format.sampleRate)
        }
        input.removeTap(onBus: 0)                   // never two taps on one bus: AVAudioEngine stops the app for it
        input.installTap(onBus: 0, bufferSize: 4096, format: format, block: tap(toModel: toModel, mono: mono))
    }

    /// The callback, made outside the main actor: iOS calls it on its audio thread.
    private func tap(toModel: Converter, mono: Converter) -> AVAudioNodeTapBlock {
        { [weak self] buffer, _ in
            guard let self else { return }
            toModel.convert(buffer) { self.heard.append($0) }
            mono.convert(buffer) { samples in
                self.lock.withLock {
                    if let writer = self.writer {
                        if !self.isPaused { writer.write(Array(samples)) }
                    } else {
                        self.before?.append(samples)
                    }
                }
            }
        }
    }

    #if DEBUG
    /// Test aid: sound from a file in place of the microphone's, 48 kHz mono, as if it had just come in.
    private var isFile = false
    func feed(_ samples: [Float], rate: Double) {
        isFile = true
        lock.withLock { if before == nil, writer == nil { before = AudioRing(capacity: Int(Self.kept * rate), rate: rate) } }
        samples.withUnsafeBufferPointer { p in
            lock.withLock {
                if let writer { if !isPaused { writer.write(Array(p)) } } else { before?.append(p) }
            }
        }
    }
    #endif

    /// Mono at one rate, from whatever the microphone gives.
    private final class Converter {
        private let converter: AVAudioConverter
        private let out: AVAudioFormat
        private let ratio: Double

        init?(from: AVAudioFormat, rate: Double) {
            guard let out = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false),
                  let converter = AVAudioConverter(from: from, to: out) else { return nil }
            converter.downmix = true                // a stereo microphone: both sides
            self.out = out
            self.converter = converter
            ratio = rate / from.sampleRate
        }

        func convert(_ buffer: AVAudioPCMBuffer, _ body: (UnsafeBufferPointer<Float>) -> Void) {
            guard let to = AVAudioPCMBuffer(pcmFormat: out, frameCapacity: AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 16) else { return }
            var given = false, error: NSError?
            converter.convert(to: to, error: &error) { _, status in
                if given {
                    status.pointee = .noDataNow
                    return nil
                }
                given = true
                status.pointee = .haveData
                return buffer
            }
            guard error == nil, let channel = to.floatChannelData?[0], to.frameLength > 0 else { return }
            body(UnsafeBufferPointer(start: channel, count: Int(to.frameLength)))
        }
    }

    /// The recording's file, in the form family voices are kept in: AAC, mono, 44.1 kHz, 64 kbps.
    private final class Writer {
        private let file: AVAudioFile
        private var converter: Converter?
        private var from: AVAudioFormat?
        private var level: RecordingLevel
        private(set) var hasFailed = false

        init(url: URL, rate: Double, level: RecordingLevel) throws {
            self.level = level
            file = try AVAudioFile(forWriting: url, settings: FamilyVoiceStore.recordingSettings, commonFormat: .pcmFormatFloat32, interleaved: false)
            takes(rate: rate)
        }

        var seconds: Double { Double(file.length) / file.processingFormat.sampleRate }

        /// The rate of the samples to come.
        func takes(rate: Double) {
            from = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false)
            converter = from.flatMap { Converter(from: $0, rate: file.processingFormat.sampleRate) }
        }

        func write(_ samples: [Float]) {
            guard !samples.isEmpty, let from, let converter,
                  let input = AVAudioPCMBuffer(pcmFormat: from, frameCapacity: AVAudioFrameCount(samples.count)),
                  let channel = input.floatChannelData?[0] else { return }
            level.apply(samples).withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: samples.count) }
            input.frameLength = AVAudioFrameCount(samples.count)
            converter.convert(input) { out in
                guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(out.count)),
                      let to = buffer.floatChannelData?[0] else { return }
                to.update(from: out.baseAddress!, count: out.count)
                buffer.frameLength = AVAudioFrameCount(out.count)
                do { try file.write(from: buffer) } catch { hasFailed = true }
            }
        }
    }
}
