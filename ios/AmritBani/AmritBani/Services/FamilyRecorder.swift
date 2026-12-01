import AVFoundation
import Foundation
import UIKit

/// Family voices (#667): records a family member reciting a bani, as AAC, mono, 64 kbps (F4), with Start,
/// Pause and Finish. The screen stays on while recording, since the reciter reads from it, and recording goes
/// on if the phone locks anyway. A call or Siri pauses it. The player is paused first, and the audio session is
/// put back after, the way Find by listening does it (KirtanListener).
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

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private weak var playback: PlaybackService?

    func start(playback: PlaybackService) async {
        guard phase == .idle || phase.isEnded else { return }
        guard await AVAudioApplication.requestRecordPermission() else {
            phase = .denied
            return
        }
        self.playback = playback
        playback.pause()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .default)
            try session.setActive(true)
            let r = try AVAudioRecorder(url: url, settings: FamilyVoiceStore.recordingSettings)
            guard r.record() else { throw CocoaError(.fileWriteUnknown) }
            recorder = r
            elapsed = 0
            phase = .recording
            UIApplication.shared.isIdleTimerDisabled = true
            observer = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil,
                                                              queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.pause() }
            }
            ticker = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard let self, let recorder = self.recorder else { return }
                    self.elapsed = recorder.currentTime
                }
            }
        } catch {
            restoreSession()
            phase = .failed(error.localizedDescription)
        }
    }

    func pause() {
        guard phase == .recording, let recorder else { return }
        recorder.pause()
        elapsed = recorder.currentTime
        phase = .paused
    }

    func resume() {
        guard phase == .paused, let recorder else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        if recorder.record() { phase = .recording }
    }

    /// Ends the recording and hands over its file.
    func finish() {
        guard phase == .recording || phase == .paused, let recorder else { return }
        elapsed = recorder.currentTime
        let url = recorder.url
        recorder.stop()
        tearDown()
        phase = .finished(url)
    }

    /// Stops and throws the recording away.
    func cancel() {
        if let recorder {
            recorder.stop()
            recorder.deleteRecording()
        }
        tearDown()
        phase = .idle
        elapsed = 0
    }

    private func tearDown() {
        ticker?.cancel()
        ticker = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        recorder = nil
        UIApplication.shared.isIdleTimerDisabled = false
        restoreSession()
    }

    /// The player's own setting back; the session is turned off only when nothing is playing.
    private func restoreSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        if playback?.isPlaying != true { try? session.setActive(false, options: .notifyOthersOnDeactivation) }
    }
}

private extension FamilyRecorder.Phase {
    var isEnded: Bool {
        switch self {
        case .finished, .denied, .failed: true
        default: false
        }
    }
}
