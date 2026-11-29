import UIKit

/// Keeps the screen awake while any reader asks (spec 3.3). Each reader holds and releases by its own
/// token, so the order screens appear and disappear in can't undo it: when a set moves to its next bani,
/// the new reader appears before the old one disappears (step 6 review, finding 3).
enum ScreenAwake {
    private static var holders: Set<UUID> = []

    static func set(_ awake: Bool, for holder: UUID) {
        if awake { holders.insert(holder) } else { holders.remove(holder) }
        UIApplication.shared.isIdleTimerDisabled = !holders.isEmpty
    }
}
