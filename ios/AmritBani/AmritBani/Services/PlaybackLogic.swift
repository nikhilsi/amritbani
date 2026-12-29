import Foundation

/// The player's rules in plain Swift, with no AVFoundation, so the test package can compile them
/// (spec 5, 7). PlaybackService calls these.
nonisolated enum PlaybackLogic {
    /// Every recording file this build can play, relative to the audio folder: audio.json's tracks and each
    /// book's recordings. Nil when any of them can't be read, so the launch clean-up never removes a
    /// listener's downloads over a read error (phone test round 5).
    /// Nil too when audio.json lists no tracks or no books: a data build that lost them mustn't delete every
    /// downloaded book (navigation re-review, finding 3).
    static func listedFiles(dataDir dir: URL) -> Set<String>? {
        guard let audio = try? DataFile.decode(AudioCatalog.self, at: dir.appendingPathComponent("audio.json")),
              !audio.tracks.isEmpty, let books = audio.books, !books.isEmpty else { return nil }
        var files = Set(audio.tracks.map(\.file))
        for book in books {
            guard let b = try? DataFile.decode(BookAudio.self, at: dir.appendingPathComponent("books/\(book.key).json")) else { return nil }
            files.formUnion(b.recordings.map(\.file))
        }
        return files
    }

    /// The saved files under `root` that `listed` doesn't name: what the launch clean-up removes. Links are
    /// resolved on both sides (on the phone /var is /private/var), so a mismatch can only keep a file,
    /// never remove a listed one. Not symlinks or folders, only regular files.
    static func unlistedFiles(in root: URL, listed: Set<String>) -> [URL] {
        let base = root.resolvingSymlinksInPath().path + "/"
        guard let items = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey]) else { return [] }
        var found: [URL] = []
        for case let url as URL in items {
            guard (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true else { continue }
            let path = url.resolvingSymlinksInPath().path
            guard path.hasPrefix(base), !listed.contains(String(path.dropFirst(base.count))) else { continue }
            found.append(url)
        }
        return found
    }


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

    /// The bani row to light at `time`, or nil when the entry there failed its check (spec 3.3).
    static func litRow(at time: Double, in entries: [TimingEntry]) -> Int? {
        guard let i = entryIndex(at: time, in: entries), entries[i].passed else { return nil }
        return entries[i].row
    }

    /// The word being recited, and how many word times its entry has: the line checks that count against
    /// its own spoken words before lighting one, so timings that don't fit the text light nothing (#673,
    /// review finding 1).
    struct LitWord: Equatable {
        let index: Int
        let count: Int
    }

    /// The word being recited in an entry (#673): the last spoken word whose start has passed, counting
    /// from 0. Nil when the entry isn't lit or has no word times, so it lights as a whole line.
    static func wordIndex(at time: Double, in entry: TimingEntry) -> Int? {
        guard entry.passed, !entry.wordStarts.isEmpty else { return nil }
        var low = 0, high = entry.wordStarts.count - 1, found = 0
        while low <= high {
            let mid = (low + high) / 2
            if entry.wordStarts[mid] <= time {
                found = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return found
    }

    /// Where a row starts in a recording, or else the next row in the bani that the recording times
    /// (a row whose timing failed, or one this length doesn't recite). Rows count every length, so a
    /// place from another length still finds its spot.
    static func startTime(fromRow row: Int, in entries: [TimingEntry]) -> Double? {
        var best: (row: Int, start: Double)?
        for e in entries where e.passed && e.row >= row {
            if best == nil || e.row < best!.row || (e.row == best!.row && e.start < best!.start) {
                best = (e.row, e.start)
            }
        }
        // No lit row from here on (a recording's dark last lines): the row's own dark entry, a spread-out
        // estimate, rather than nothing (step 8 review, finding 3).
        return best?.start ?? entries.first { $0.row == row }?.start
    }

    // MARK: Previous and Next (spec 3.3)

    /// Where Next goes: the start of the next lit row after the one playing at `time`. Nil at the last
    /// line, so a set can step to its next bani.
    static func nextLineStart(after time: Double, in entries: [TimingEntry]) -> Double? {
        let current = entryIndex(at: time, in: entries) ?? -1
        return entries.indices.first { $0 > current && entries[$0].passed && entries[$0].start > time }.map { entries[$0].start }
    }

    /// Where Previous goes: the start of the line playing, when more than `grace` seconds have gone by
    /// (the way a music player restarts a song), else the start of the lit line before it. Nil before the
    /// first line, so a set can step to its previous bani.
    static func previousLineStart(before time: Double, in entries: [TimingEntry], grace: Double = 2) -> Double? {
        guard let current = entryIndex(at: time, in: entries) else { return nil }
        if entries[current].passed, time - entries[current].start > grace { return entries[current].start }
        return entries.indices.last { $0 < current && entries[$0].passed }.map { entries[$0].start }
    }

    // MARK: Sets (spec 3.3)

    /// A set's playlist: each bani's recording at the length, in the set's order, with each bani's chosen
    /// voice (`voices`, by bani) and the fallback rule. Banis with no recording at that length are left out.
    static func playlist(banis: [Int], length: String, voices: [Int: Int], in tracks: [AudioTrack]) -> [AudioTrack] {
        banis.compactMap { track(forBani: $0, length: length, preferredVoice: voices[$0], in: tracks)?.track }
    }

    // MARK: Choosing a recording (spec 3.6)

    /// The voices that recite a bani at a length, in order, for the voice picker.
    static func voices(forBani bani: Int, length: String, in tracks: [AudioTrack]) -> [AudioTrack] {
        tracks.filter { $0.bani == bani && $0.lengths.contains(length) }.sorted { $0.voiceId < $1.voiceId }
    }

    /// The recording to play for a bani at a length: the chosen voice when it recites that length, else
    /// the default voice, else the first voice that does. `fellBack` says the voice wanted (the chosen
    /// one, or the default when none was chosen) recites this bani but not at this length, so the screen
    /// can say which voice is playing. Nil when no recording has that length.
    static func track(forBani bani: Int, length: String, preferredVoice: Int?, in tracks: [AudioTrack]) -> (track: AudioTrack, fellBack: Bool)? {
        let candidates = tracks.filter { $0.bani == bani && $0.lengths.contains(length) }.sorted { $0.voiceId < $1.voiceId }
        guard !candidates.isEmpty else { return nil }
        if let voice = preferredVoice, let t = candidates.first(where: { $0.voiceId == voice }) { return (t, false) }
        let pick = candidates.first { $0.voiceId == defaultVoiceId } ?? candidates[0]
        let wanted = preferredVoice ?? defaultVoiceId
        return (pick, pick.voiceId != wanted && tracks.contains { $0.bani == bani && $0.voiceId == wanted })
    }

    /// Where a set's Continue picks up (spec 3.4): the saved bani, or, when it has no recording at the
    /// length now chosen, the next bani in the set that has one (step 6 review, finding 7). `fromPlace`
    /// says to resume inside it rather than from its top. Nil when nothing after it has a recording.
    static func continueIndex(savedBani: Int, setBanis: [Int], playlistBanis: [Int]) -> (index: Int, fromPlace: Bool)? {
        if let i = playlistBanis.firstIndex(of: savedBani) { return (i, true) }
        guard let position = setBanis.firstIndex(of: savedBani) else { return nil }
        let later = Set(setBanis[(position + 1)...])
        return playlistBanis.firstIndex { later.contains($0) }.map { ($0, false) }
    }

    // MARK: Whole books (spec 3.3, 3.4, step 8)

    /// The voice the whole books start with (spec 3.6): Master Darshan Singh Ji.
    static let defaultBookVoiceId = 101

    /// The place key for a book: one place per book, whatever the voice (spec 3.4).
    static func bookKey(source: String) -> String { "book.\(source)" }

    /// The Sehaj Paath's own place in a book (Nikhil, Nov 29): kept apart from the book's place, so looking
    /// up a shabad doesn't move it. From a book key ("book.G") or a source ("G").
    static func sehajKey(source: String) -> String { "sehaj.\(source)" }
    static func sehajKey(bookKey: String) -> String { sehajKey(source: String(bookKey.dropFirst("book.".count))) }

    /// Where a page starts: the recording (its place in the book's list) and the seconds into it.
    static func start(ofPage page: Int, in book: BookAudio) -> (index: Int, seconds: Double)? {
        guard let v = book.pageStarts[String(page)], v.count >= 2,
              let i = book.recordings.firstIndex(where: { $0.track == Int(v[0]) }) else { return nil }
        return (i, v[1])
    }

    /// The recordings that recite some of a page, in order: those whose pages cover it.
    static func recordings(coveringPage page: Int, in book: BookAudio) -> [Int] {
        book.recordings.indices.filter { i in
            guard let p = book.recordings[i].pages, p.count == 2 else { return false }
            return p[0] <= page && page <= p[1]
        }
    }

    /// The recording that recites a row of the book (its place in the line order), or, for a row no
    /// recording holds, the first one after it (spec 3.4: on to the next line that exists).
    static func recording(holdingRow row: Int, in book: BookAudio) -> Int? {
        book.recordings.firstIndex { r in (r.firstLine ?? Int.max) <= row && row <= r.lastLine }
            ?? book.recordings.firstIndex { ($0.firstLine ?? -1) > row }
    }

    /// Where a saved book place picks up in this voice (spec 3.4): the same recording by time, else the
    /// recording that recites the saved row, at that row or the next one it times. `entries` gives a
    /// recording's timings by track.
    static func resume(place: Place, in book: BookAudio, entries: (Int) -> [TimingEntry]) -> (index: Int, seconds: Double)? {
        if let i = book.recordings.firstIndex(where: { $0.track == place.track }) { return (i, place.seconds) }
        guard let row = place.row, let i = recording(holdingRow: row, in: book) else { return nil }
        return (i, startTime(fromRow: row, in: entries(book.recordings[i].track)) ?? 0)
    }

    // MARK: Places (spec 3.4)

    /// Where to start after a saved place (spec 3.4). The same recording resumes by time. A different one
    /// (another voice or length) resumes at the saved row, or the next row it times.
    static func resumeTime(place: Place, track: Int, entries: [TimingEntry]) -> Double {
        if place.track == track { return place.seconds }
        guard let row = place.row else { return 0 }
        return startTime(fromRow: row, in: entries) ?? 0
    }

    /// The row "Continue from" names, among the rows on screen (in order): the saved row, or, when this length
    /// doesn't show it, the next one that does, which is where the player goes on too. Nil past the last.
    static func continueRow(saved row: Int, shown rows: [Int]) -> Int? {
        rows.first { $0 >= row }
    }
}

/// A saved place in a bani or book: the recording, the seconds into it, and the line playing with its
/// row in the bani (spec 3.4).
nonisolated struct Place: Codable, Equatable {
    let track: Int
    let seconds: Double
    let lineId: Int?
    let row: Int?
}
