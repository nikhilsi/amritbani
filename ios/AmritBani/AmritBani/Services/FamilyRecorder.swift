import AVFoundation
import Foundation
import UIKit

/// Family voices (#667): records a family member reciting a bani, as AAC, mono, 64 kbps (F4), with Start,
/// Pause and Finish. The screen stays on while recording, since the reciter reads from it, and recording goes
/// on if the phone locks anyway. A call or Siri pauses it, and Resume carries on; it doesn't resume by itself,
/// so nothing is recorded that wasn't meant to be. The player is paused first, and the audio session is put
/// back after, only when this turned it on (review finding 3), the way Find by listening does it.
///
/// A recording of a shabad (#804) can carry on from Find by listening instead: `take` goes on with its microphone
/// and starts with what it had already heard.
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

    @ObservationIgnored private var recorder: (any SoundRecorder)?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private weak var playback: PlaybackService?
    /// Whether this recorder set the audio session, so stopping only undoes what it did.
    @ObservationIgnored private var sessionOn = false
    @ObservationIgnored private let awake = UUID()
    /// Start was tapped and the microphone isn't on yet: a second tap does nothing.
    @ObservationIgnored private var isStarting = false

    func start(playback: PlaybackService) async {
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
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        do {
            let session = AVAudioSession.sharedInstance()
            sessionOn = true
            try session.setCategory(.record, mode: .default)
            try session.setActive(true)
            let r = try AVAudioRecorder(url: url, settings: FamilyVoiceStore.recordingSettings)
            guard r.goOn() else { throw CocoaError(.fileWriteUnknown) }
            run(r)
        } catch {
            restoreSession()
            phase = .failed(error.localizedDescription)
        }
    }

    /// Goes on with Find by listening's microphone, from the 30 seconds before now.
    func take(_ microphone: LiveMicrophone, playback: PlaybackService) {
        guard !isStarting, phase == .idle else { return }
        self.playback = playback
        playback.keepPlace()
        sessionOn = true                                    // the listener turned it on, and this puts it back
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        do {
            try microphone.record(to: url)
            run(microphone)
        } catch {
            microphone.stop()
            restoreSession()
            phase = .failed(error.localizedDescription)
        }
    }

    private func run(_ r: any SoundRecorder) {
        recorder = r
        elapsed = r.seconds
        phase = .recording
        watchPlayback()
        ScreenAwake.set(true, for: awake)          // through the app's keeper, so the reader's own hold stays
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pause() }
        })
        // EarPods plugged in or out stops the microphone's engine. AVAudioRecorder carries on by itself.
        if r is LiveMicrophone {
            observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.phase == .recording, self.recorder?.goOn() == false else { return }
                    self.finish()
                }
            })
        }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, let recorder = self.recorder else { return }
                self.elapsed = recorder.seconds
            }
        }
    }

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
        guard phase == .recording, let recorder else { return }
        recorder.wait()
        elapsed = recorder.seconds
        phase = .paused
    }

    func resume() {
        guard phase == .paused, let recorder else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        if recorder.goOn() {
            phase = .recording
        } else {
            // It couldn't carry on: keep what was recorded rather than lose it.
            finish()
        }
    }

    /// Ends the recording and hands over its file.
    func finish() {
        guard phase == .recording || phase == .paused, let recorder else { return }
        elapsed = recorder.seconds
        let url = recorder.end()
        tearDown()
        phase = .finished(url)
    }

    /// Stops and throws the recording away.
    func cancel() {
        if let recorder {
            try? FileManager.default.removeItem(at: recorder.end())
        }
        tearDown()
        phase = .idle
        elapsed = 0
    }

    private func tearDown() {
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

/// What a recording is made with: iOS's own recorder, or the microphone Find by listening had on.
@MainActor
private protocol SoundRecorder: AnyObject {
    var seconds: Double { get }
    func goOn() -> Bool
    func wait()
    /// Ends it and gives back its file.
    func end() -> URL
}

extension AVAudioRecorder: SoundRecorder {
    fileprivate var seconds: Double { currentTime }
    fileprivate func goOn() -> Bool { record() }
    fileprivate func wait() { pause() }
    fileprivate func end() -> URL {
        stop()
        return url
    }
}

extension LiveMicrophone: SoundRecorder {
    fileprivate func goOn() -> Bool { resume() }
    fileprivate func wait() { pause() }
    fileprivate func end() -> URL {
        stop()
        return url ?? FileManager.default.temporaryDirectory
    }
}
