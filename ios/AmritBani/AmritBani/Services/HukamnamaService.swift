import Foundation
import Network

/// Today's Hukamnama from Sri Harmandir Sahib (spec 3.1). BaniDB gives the day's shabads; AmritBani
/// takes only their date and line IDs and shows the text from the bundle. The last one is kept with its
/// date, so it still shows offline, and the screen says which day it's for. The day follows Amritsar,
/// so in North America it changes during the evening.
@Observable
final class HukamnamaService {
    struct Hukamnama: Codable, Equatable {
        let year: Int
        let month: Int
        let day: Int
        let lineIds: [Int]
        /// BaniDB says whether this is the newest it has; early in Amritsar's morning it may still be
        /// yesterday's.
        let isLatest: Bool
    }

    private(set) var current: Hukamnama?
    /// The last fetch failed (offline, or BaniDB didn't answer), so the screen can say why it shows an
    /// older one (step 9 review, finding 6).
    private(set) var lastFetchFailed = false
    /// When BaniDB last answered in this run, so the screen only says today's isn't posted once it has asked.
    private(set) var lastAnswer: Date?
    @ObservationIgnored private var lastTry: Date?
    /// The request under way: the launch and Home both ask, and one is enough.
    @ObservationIgnored private var asking: Task<Void, Never>?
    /// After a failed try, waits for the internet to come back.
    @ObservationIgnored private var monitor: NWPathMonitor?
    private static let key = "hukamnama"
    private static let url = URL(string: "https://api.banidb.com/v2/hukamnamas/today")!

    init() {
        current = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Hukamnama.self, from: $0) }
        #if DEBUG
        // Test aid: launch with "-ABHukamnama 2026-12-06:30905-30925" (a date, then its first and last line
        // IDs) to show that day's and never fetch, so tests see the same screen every day (review, Dec 6).
        if let pin = Self.pinned {
            current = pin
            lastAnswer = Date()
        }
        #endif
    }

    #if DEBUG
    private static let pinned: Hukamnama? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-ABHukamnama"), i + 1 < args.count else { return nil }
        let parts = args[i + 1].split(separator: ":")
        let date = parts.first?.split(separator: "-").compactMap { Int($0) } ?? []
        let ids = parts.count > 1 ? parts[1].split(separator: "-").compactMap { Int($0) } : []
        guard date.count == 3, ids.count == 2, ids[0] <= ids[1] else { return nil }
        return Hukamnama(year: date[0], month: date[1], day: date[2], lineIds: Array(ids[0]...ids[1]), isLatest: true)
    }()
    #endif

    /// What to say under the one shown, when it isn't today's.
    var note: HukamnamaLogic.Note? {
        guard let current else { return nil }
        return HukamnamaLogic.note(isTodays: current.dateMatches(Self.amritsarToday()), lastFailed: lastFetchFailed,
                                   lastAnswer: lastAnswer, now: Date())
    }

    /// Fetch when the one kept isn't today's in Amritsar or wasn't the newest (HukamnamaLogic.shouldAsk). A failed
    /// fetch keeps the last one, and tries again when the internet comes back.
    func refresh() async {
        #if DEBUG
        if Self.pinned != nil { return }
        #endif
        if let asking {
            await asking.value
            return
        }
        let hasTodays = current.map { $0.isLatest && $0.dateMatches(Self.amritsarToday()) } ?? false
        guard HukamnamaLogic.shouldAsk(now: Date(), lastTry: lastTry, lastFailed: lastFetchFailed, hasOne: current != nil,
                                       hasTodays: hasTodays) else { return }
        // Its own task, so leaving the screen that asked doesn't cancel it and read as a failure.
        let task = Task { await fetch() }
        asking = task
        await task.value
        asking = nil
    }

    private func fetch() async {
        lastTry = Date()
        var request = URLRequest(url: Self.url, timeoutInterval: 20)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let today = Self.parse(data) else {
            lastFetchFailed = true
            askWhenOnline()
            return
        }
        lastFetchFailed = false
        lastAnswer = Date()
        monitor?.cancel()
        monitor = nil
        current = today
        UserDefaults.standard.set(try? JSONEncoder().encode(today), forKey: Self.key)
    }

    /// The screen says a new one comes when the phone is online, so ask then. Only on the internet coming back:
    /// a failure while online waits for the next time the app or the screen opens.
    private func askWhenOnline() {
        guard monitor == nil else { return }
        let m = NWPathMonitor()
        var wasOffline = false
        m.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            MainActor.assumeIsolated {
                if online, wasOffline {
                    self?.lastTry = nil
                    Task { await self?.refresh() }
                }
                wasOffline = !online
            }
        }
        m.start(queue: .main)
        monitor = m
    }

    /// The parts of BaniDB's answer AmritBani uses: the date and every verse's line ID, in order.
    static func parse(_ data: Data) -> Hukamnama? {
        struct Answer: Decodable {
            struct Day: Decodable { let gregorian: Gregorian }
            struct Gregorian: Decodable { let month: Int; let date: Int; let year: Int }
            struct Shabad: Decodable { let verses: [Verse] }
            struct Verse: Decodable { let verseId: Int }
            let isLatest: Bool?
            let date: Day
            let shabads: [Shabad]
        }
        guard let a = try? JSONDecoder().decode(Answer.self, from: data) else { return nil }
        let ids = a.shabads.flatMap { $0.verses.map(\.verseId) }
        guard !ids.isEmpty else { return nil }
        return Hukamnama(year: a.date.gregorian.year, month: a.date.gregorian.month, day: a.date.gregorian.date,
                         lineIds: ids, isLatest: a.isLatest ?? true)
    }

    static func amritsarToday() -> DateComponents { HukamnamaLogic.amritsarDay(Date()) }
}

extension HukamnamaService.Hukamnama {
    func dateMatches(_ c: DateComponents) -> Bool { c.year == year && c.month == month && c.day == day }

    /// "Sunday, November 29", the day it's for.
    var dayName: String {
        var c = DateComponents()
        c.year = year; c.month = month; c.day = day; c.hour = 12
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        guard let date = calendar.date(from: c) else { return "\(month)/\(day)/\(year)" }
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
        return f.string(from: date)
    }
}
