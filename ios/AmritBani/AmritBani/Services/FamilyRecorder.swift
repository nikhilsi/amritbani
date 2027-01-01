import AVFoundation
import Foundation
import UIKit

/// Family voices (#667): records a family member reciting a bani, as AAC, mono, 64 kbps (F4), with Start,
/// Pause and Finish. The screen stays on while recording, since the reciter reads from it, and recording goes
/// on if the phone locks anyway. A call pauses it, and Resume carries on; it doesn't resume by itself,
/// so nothing is recorded that wasn't meant to be. The player is paused first, and the audio session is put
/// back after, only when this turned it on (review finding 3), the way Find by listening does it.
///
/// A recording of a shabad (#804) can carry on from Find by listening instead: `take` goes on with its microphone
/// and starts with what it had already heard.
///
/// Every recording is made with LiveMicrophone, whose file stays open through a call. iOS's own AVAudioRecorder, used
/// before, starts its file over when it's resumed after one, and what was recorded before the call is gone (found on an
/// iPhone 18 Pro Max, iOS 27.3, Dec 31).
@MainActor
@Observable
final class FamilyRecorder {
    enum Phase: Equatable {
        case idle
        case recording
        case paused
        case finished(URL)
        case denied
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    /// Seconds recorded so far.
    private(set) var elapsed: Double = 0
    /// Resume was tapped, and iOS hasn't given the microphone back yet.
    private(set) var isResuming = false

    @ObservationIgnored private var recorder: LiveMicrophone?
    @ObservationIgnored private var resuming: Task<Void, Never>?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private weak var playback: PlaybackService?
    /// Whether this recorder set the audio session, so stopping only undoes what it did.
    @ObservationIgnored private var sessionOn = false
    /// How the microphone was turned on: as it is for Find by listening, or levelled by iOS.
    @ObservationIgnored private var mode = AVAudioSession.Mode.default
    @ObservationIgnored private let awake = UUID()
    /// Start was tapped and the microphone isn't on yet: a second tap does nothing.
    @ObservationIgnored private var isStarting = false

    /// Records to `file`, an .aac (RecordingFile).
    func start(playback: PlaybackService, to file: URL) async {
        guard !isStarting, phase == .idle || phase == .denied || phase.isFailed else { return }
        isStarting = true
        defer { isStarting = false }
        guard await AVAudioApplication.requestRecordPermission() else {
            phase = .denied
            return
        }
        self.playback = playback
        playback.pause()
        playback.keepPlace()        // Play from AirPods mustn't move a finished set's screen from under the recording
        let microphone = LiveMicrophone()
        do {
            let session = AVAudioSession.sharedInstance()
            sessionOn = true
            mode = .default
            try session.setCategory(.record, mode: mode)
            try session.setActive(true)
            try microphone.start()
            try microphone.record(to: file, raised: false)
            run(microphone)
        } catch {
            microphone.stop()
            restoreSession()
            phase = .failed(error.localizedDescription)
        }
    }

    /// Goes on with Find by listening's microphone, from the 30 seconds before now.
    func take(_ microphone: LiveMicrophone, playback: PlaybackService, to file: URL) {
        guard !isStarting, phase == .idle else { return }
        self.playback = playback
        playback.keepPlace()
        sessionOn = true                                    // the listener turned it on, and this puts it back
        mode = .measurement
        do {
            try microphone.record(to: file, raised: true)
            run(microphone)
        } catch {
            microphone.stop()
            restoreSession()
            phase = .failed(error.localizedDescription)
        }
    }

    private func run(_ microphone: LiveMicrophone) {
        recorder = microphone
        elapsed = microphone.seconds
        phase = .recording
        watchPlayback()
        ScreenAwake.set(true, for: awake)          // through the app's keeper, so the reader's own hold stays
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            // iOS says when it ends too, which can come after Resume was tapped.
            guard note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue else { return }
            MainActor.assumeIsolated { self?.pause() }
        })
        // EarPods plugged in or out stops the microphone's engine. It's replaced once iOS's message has been answered: an
        // engine let go while answering can hang the app (AVAudioEngine.h).
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.microphoneChanged() }
        })
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, let recorder = self.recorder else { return }
                self.elapsed = recorder.seconds
                if recorder.hasFailed {             // the phone is full: what's there is saved, or said to be unsaved
                    self.finish()
                    return
                }
            }
        }
        #if DEBUG
        changeMicrophoneIfAsked()
        #endif
    }

    /// The recording goes on with the microphone as it is now. If iOS doesn't give it just then, it's asked for again, as
    /// Resume does; a call coming in ends that.
    private func microphoneChanged() {
        guard phase == .recording, let recorder, !recorder.isRunning else { return }
        let goesOn = recorder.resume()
        #if DEBUG
        noteMicrophone("its engine stopped at \(recorder.seconds) s, \(goesOn ? "on again at once" : "asking again")")
        #endif
        if !goesOn {
            pause()
            resume()
        }
    }

    #if DEBUG
    /// Test aid: "-ABChangeMicrophone" turns the iPhone's microphone to stereo 8 seconds into a recording, which stops its
    /// engine as EarPods do. What happened goes into Voices/microphone.txt, which scripts/phone-recording-tests.sh prints.
    private func changeMicrophoneIfAsked() {
        guard ProcessInfo.processInfo.arguments.contains("-ABChangeMicrophone") else { return }
        Task {
            try? await Task.sleep(for: .seconds(8))
            let session = AVAudioSession.sharedInstance()
            do {
                guard let input = session.availableInputs?.first(where: { $0.portType == .builtInMic }),
                      let source = input.dataSources?.first(where: { $0.supportedPolarPatterns?.contains(.stereo) == true }) else {
                    return noteMicrophone("no stereo here")
                }
                try session.setPreferredInput(input)
                try source.setPreferredPolarPattern(.stereo)
                try input.setPreferredDataSource(source)
                try session.setPreferredInputOrientation(.portrait)
                try? await Task.sleep(for: .seconds(2))
                noteMicrophone("changed, now \(session.inputNumberOfChannels) channels")
            } catch {
                noteMicrophone("couldn't be changed: \(error)")
            }
        }
    }

    private func noteMicrophone(_ what: String) {
        guard let recorder, let folder = recorder.url?.deletingLastPathComponent().deletingLastPathComponent() else { return }
        let file = folder.appendingPathComponent("microphone.txt")
        let before = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try? (before + "microphone: " + what + "\n").write(to: file, atomically: true, encoding: .utf8)
    }
    #endif

    /// The paath started from the lock screen, Control Center or AirPods while recording: it's paused again, so it
    /// isn't left "playing" silently under the microphone. The recording goes on.
    private func watchPlayback() {
        withObservationTracking { _ = playback?.isPlaying } onChange: { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                guard self.recorder != nil else { return }
                if self.playback?.isPlaying == true { self.playback?.pause() }
                self.watchPlayback()
            }
        }
    }

    func pause() {
        stopResuming()                      // another call came in while Resume was waiting
        guard phase == .recording, let recorder else { return }
        recorder.pause()
        elapsed = recorder.seconds
        phase = .paused
    }

    /// Goes on with the same recording. Right after another app had the sound, iOS refuses the microphone for a while
    /// (5 seconds on an iPhone 18 Pro Max), so it's asked again for up to 10. Still paused if it never comes, in the
    /// middle of a call: Finish keeps what was recorded.
    func resume() {
        guard phase == .paused, resuming == nil else { return }
        isResuming = true
        resuming = Task { [weak self] in
            let end = ContinuousClock.now + .seconds(10)            // by the clock: it can't start minutes later by itself
            while ContinuousClock.now < end {
                guard let self, !Task.isCancelled, let recorder = self.recorder else { return }
                if self.turnOn(), recorder.resume() {
                    self.phase = .recording
                    break
                }
                try? await Task.sleep(for: .milliseconds(500))
            }
            if !Task.isCancelled { self?.stopResuming() }
        }
    }

    /// The audio session set for recording again: Learn or Find by listening in a second iPad window leaves it set for
    /// playing.
    private func turnOn() -> Bool {
        let session = AVAudioSession.sharedInstance()
        return (try? session.setCategory(.record, mode: mode)) != nil && (try? session.setActive(true)) != nil
    }

    private func stopResuming() {
        resuming?.cancel()
        resuming = nil
        isResuming = false
    }

    /// Ends the recording and hands over its file.
    func finish() {
        guard phase == .recording || phase == .paused, let recorder else { return }
        elapsed = recorder.seconds
        recorder.stop()
        tearDown()
        phase = recorder.url.map { .finished($0) } ?? .idle
    }

    /// Stops and throws the recording away.
    func cancel() {
        if let recorder {
            recorder.stop()
            recorder.url.map { try? FileManager.default.removeItem(at: $0) }
        }
        tearDown()
        phase = .idle
        elapsed = 0
    }

    private func tearDown() {
        stopResuming()
        ticker?.cancel()
        ticker = nil
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        recorder = nil
        ScreenAwake.set(false, for: awake)
        restoreSession()
    }

    /// The player's own setting back; the session is turned off only when nothing is playing. Nothing at all
    /// when this never set it (closed before Start).
    private func restoreSession() {
        guard sessionOn else { return }
        sessionOn = false
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        if playback?.isPlaying != true { try? session.setActive(false, options: .notifyOthersOnDeactivation) }
    }
}

private extension FamilyRecorder.Phase {
    var isFailed: Bool {
        if case .failed = self { true } else { false }
    }
}
