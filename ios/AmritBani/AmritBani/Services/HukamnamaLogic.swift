import Foundation

/// When to ask BaniDB for the Hukamnama, and what the screen may say about an older one: plain Swift, so the
/// tests can run it. The day is Amritsar's.
nonisolated enum HukamnamaLogic {
    /// What to say under a Hukamnama that isn't today's.
    enum Note: Equatable {
        /// BaniDB answered today and this is still its newest.
        case notPostedYet
        /// The last try failed.
        case offline
    }

    static func amritsarDay(_ date: Date) -> DateComponents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        return calendar.dateComponents([.year, .month, .day], from: date)
    }

    /// Whether to ask now. BaniDB keeps its answer for 30 minutes, so asking again sooner is no use, except when
    /// there's nothing to show, when Amritsar's day has changed since the last try, or a minute after a try that
    /// failed.
    static func shouldAsk(now: Date, lastTry: Date?, lastFailed: Bool, hasOne: Bool, hasTodays: Bool) -> Bool {
        if hasTodays { return false }
        guard let lastTry, hasOne else { return true }
        if amritsarDay(lastTry) != amritsarDay(now) { return true }
        return now.timeIntervalSince(lastTry) > (lastFailed ? 60 : 30 * 60)
    }

    /// Nil when it's today's, and while the app hasn't asked yet today: then nothing is known about today's.
    static func note(isTodays: Bool, lastFailed: Bool, lastAnswer: Date?, now: Date) -> Note? {
        if isTodays { return nil }
        if lastFailed { return .offline }
        guard let lastAnswer, amritsarDay(lastAnswer) == amritsarDay(now) else { return nil }
        return .notPostedYet
    }
}
