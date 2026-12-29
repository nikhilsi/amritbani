import Foundation

/// The rules behind Settings, Downloads in plain Swift, so the tests can run them. A voice's or a book's
/// recordings all download at once in the background session, so few finish until near the end. Counting only
/// finished files held the line still for minutes on a whole book (found in ShirdiVani's copy, Dec 6; its
/// DownloadProgress is the base of this one).
nonisolated enum DownloadProgress {
    /// What a row shows: the bytes of its recordings on the phone, and the bytes received so far of those still
    /// downloading. Each recording counts once: from the phone when it's there, else what has been received, up to
    /// its size. Never less than `shown`, what the row showed last in this download, so the line doesn't go back
    /// when a file fails its check, and never more than the row's total.
    static func bytes(of tracks: [(track: Int, bytes: Int)], stored: Set<Int>, received: [Int: Int], shown: Int) -> Int {
        var total = 0, count = 0
        for t in tracks {
            total += t.bytes
            count += stored.contains(t.track) ? t.bytes : min(t.bytes, received[t.track] ?? 0)
        }
        return min(total, max(shown, count))
    }

    /// What the background session is doing for us, rebuilt from its listing: our own tasks recorded since the
    /// listing was asked for (`asked`, a downloadAll call), which it can't have, and the listed ones that haven't
    /// ended or been stopped. `starting`: tracks whose tasks are being made now, recorded when they are.
    static func running(ours: [Int: (track: Int, bytes: Int, call: Int)], listed: [(id: Int, track: Int, bytes: Int)],
                        asked: Int, ended: Set<Int>, starting: Set<Int>) -> [Int: (track: Int, bytes: Int, call: Int)] {
        var next = ours.filter { $0.value.call > asked }
        for t in listed where !ended.contains(t.id) && !starting.contains(t.track) && next[t.id] == nil {
            next[t.id] = (t.track, t.bytes, 0)
        }
        return next
    }

    /// The last downloadAll call whose tasks a listing asked for now is sure to have. A call still `making` its tasks
    /// may have some the listing misses.
    static func asked(calls: Int, making: [Int]) -> Int { min(calls, (making.min() ?? .max) - 1) }

    /// Whether Stop cancels a task the session lists for one of the stopped tracks: one already marked as stopped,
    /// or one nobody has asked for since. Download tapped right after Stop makes new tasks, which stay; the old
    /// ones still go.
    static func stops(task: Int, track: Int, ended: Set<Int>, running: Set<Int>, starting: Set<Int>) -> Bool {
        ended.contains(task) || (!running.contains(task) && !starting.contains(track))
    }

    /// The number of the next try after `tries` that came back wrong (nil: the first), or nil to give up.
    static func nextTry(after tries: Int?) -> Int? {
        let next = (tries ?? 1) + 1
        return next <= maxTries ? next : nil
    }

    /// The most tries a recording gets before the download gives up on it. iOS retries a lost connection by
    /// itself; this is for an answer that isn't the whole file.
    static let maxTries = 3

    /// How long to wait before try number `next` (2, 3): the server gets a moment.
    static func delay(beforeTry next: Int) -> TimeInterval { next <= 2 ? 5 : 30 }
}
