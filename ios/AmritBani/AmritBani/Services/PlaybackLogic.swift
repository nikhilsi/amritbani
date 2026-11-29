import Foundation

/// The player's rules in plain Swift, with no AVFoundation, so the test package can compile them
/// (spec 5, 7). PlaybackService calls these.
nonisolated enum PlaybackLogic {

    /// The speeds offered (spec 3.5): Nikhil's list from Nov 11 plus 0.75x.
    static let speeds: [Float] = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2]

    /// The voice the daily banis start with (spec 3.6): Bhai Rajinderpal Singh, Khalis artist 10.
    static let defaultVoiceId = 10

    // MARK: The current line

    /// The entry playing at `time`: the last one starting at or before it. Entries are back to back, so a
    /// short silence between lines keeps the line before lit. Nil before the first line starts.
    static func entryIndex(at time: Double, in entries: [TimingEntry]) -> Int? {
        var low = 0, high = entries.count - 1, found: Int?
        while low <= high {
            let mid = (low + high) / 2
            if entries[mid].start <= time {
                found = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return found
    }

    /// The line to light up at `time`, or nil when the entry there failed its check (spec 3.3).
    static func litLine(at time: Double, in entries: [TimingEntry]) -> Int? {
        guard let i = entryIndex(at: time, in: entries), entries[i].passed else { return nil }
        return entries[i].lineId
    }

    /// Where a line starts in a recording: its first passed occurrence (a reciter may repeat a line).
    static func start(ofLine lineId: Int, in entries: [TimingEntry]) -> Double? {
        entries.first { $0.lineId == lineId && $0.passed }?.start
    }

    // MARK: Choosing a recording (spec 3.6)

    /// The recording to play for a bani at a length: the chosen voice when it recites that length, else
    /// the default voice, else the first voice that does. `fellBack` says the chosen voice didn't have it,
    /// so the screen can say which voice is playing. Nil when no recording has that length.
    static func track(forBani bani: Int, length: String, preferredVoice: Int?, in tracks: [AudioTrack]) -> (track: AudioTrack, fellBack: Bool)? {
        let candidates = tracks.filter { $0.bani == bani && $0.lengths.contains(length) }.sorted { $0.voiceId < $1.voiceId }
        guard !candidates.isEmpty else { return nil }
        if let voice = preferredVoice, let t = candidates.first(where: { $0.voiceId == voice }) { return (t, false) }
        let pick = candidates.first { $0.voiceId == defaultVoiceId } ?? candidates[0]
        return (pick, preferredVoice != nil && preferredVoice != pick.voiceId)
    }

    // MARK: Places (spec 3.4)

    /// Where to start after a saved place. The same recording resumes by time. A different one (another
    /// voice or length) resumes at the saved line, or the next line at the new length that the new
    /// recording times. `lineOrder` is the bani's line IDs at the new length, in order.
    static func resumeTime(place: Place, track: Int, entries: [TimingEntry], lineOrder: [Int]) -> Double {
        if place.track == track { return place.seconds }
        guard let lineId = place.lineId else { return 0 }
        if let t = start(ofLine: lineId, in: entries) { return t }
        guard let from = lineOrder.firstIndex(of: lineId) else { return 0 }
        for next in lineOrder[from...] {
            if let t = start(ofLine: next, in: entries) { return t }
        }
        return 0
    }
}

/// A saved place in a bani or book: the recording, the seconds into it and the line playing (spec 3.4).
nonisolated struct Place: Codable, Equatable {
    let track: Int
    let seconds: Double
    let lineId: Int?
}
