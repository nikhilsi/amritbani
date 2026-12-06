import Foundation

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
    @ObservationIgnored private var lastTry = Date.distantPast
    private static let key = "hukamnama"
    private static let url = URL(string: "https://api.banidb.com/v2/hukamnamas/today")!

    init() {
        current = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Hukamnama.self, from: $0) }
        #if DEBUG
        // Test aid: launch with "-ABHukamnama 2026-12-06:30905-30925" (a date, then its first and last line
        // IDs) to show that day's and never fetch, so tests see the same screen every day (review, Dec 6).
        if let pin = Self.pinned { current = pin }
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

    /// Fetch when the one kept isn't today's in Amritsar or wasn't the newest, at most every 30 minutes
    /// (BaniDB caches it for 30). A failed fetch keeps the last one.
    func refresh() async {
        #if DEBUG
        if Self.pinned != nil { return }
        #endif
        guard Date().timeIntervalSince(lastTry) > 30 * 60 || current == nil else { return }
        if let current, current.isLatest, current.dateMatches(Self.amritsarToday()) { return }
        lastTry = Date()
        var request = URLRequest(url: Self.url, timeoutInterval: 20)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let today = Self.parse(data) else {
            lastFetchFailed = true
            return
        }
        lastFetchFailed = false
        current = today
        UserDefaults.standard.set(try? JSONEncoder().encode(today), forKey: Self.key)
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

    static func amritsarToday() -> DateComponents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        return calendar.dateComponents([.year, .month, .day], from: Date())
    }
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
