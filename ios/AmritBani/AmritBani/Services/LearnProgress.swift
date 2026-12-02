import Foundation

/// Learn's progress (#645, docs/learn-spec.md L8): for each bani, the last line reached and the lines recited right
/// from memory. Kept on the phone in UserDefaults, like the reader's places. Learn opens at the line after the last
/// one reached; the Learn button shows Learn, Learning or Learned.
@MainActor
@Observable
final class LearnProgress {
    struct Entry: Codable, Equatable {
        var last: Int?
        var learned: Set<Int> = []
    }

    enum Status { case new, learning, learned }

    private(set) var entries: [String: Entry] = [:]
    private let key = "learnProgress"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([String: Entry].self, from: data) {
            entries = saved
        }
    }

    /// The bani's status over the rows a lesson can teach.
    func status(bani: Int, rows: [Int]) -> Status {
        guard let e = entries[String(bani)], e.last != nil || !e.learned.isEmpty else { return .new }
        return !rows.isEmpty && rows.allSatisfy(e.learned.contains) ? .learned : .learning
    }

    /// Where a lesson opens: the last line recited, again until it's learned, then the one after it. With another
    /// voice or length the same row may not be there: the next row after it (review findings 6 and 7). After the
    /// last line, the first one not yet learned.
    func startIndex(bani: Int, rows: [Int]) -> Int {
        guard let e = entries[String(bani)], let last = e.last, let i = rows.firstIndex(where: { $0 >= last }) else { return 0 }
        guard rows[i] == last, e.learned.contains(last) else { return i }
        if i + 1 < rows.count { return i + 1 }
        return rows.firstIndex { !e.learned.contains($0) } ?? 0
    }

    func reached(bani: Int, row: Int) {
        entries[String(bani), default: Entry()].last = row
        save()
    }

    func learned(bani: Int, row: Int) {
        entries[String(bani), default: Entry()].learned.insert(row)
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) { UserDefaults.standard.set(data, forKey: key) }
    }
}
