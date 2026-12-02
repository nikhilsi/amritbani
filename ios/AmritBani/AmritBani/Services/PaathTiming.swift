import Foundation

/// Family voices (#667): times a recited paath on the phone the way the pipeline timed the catalog's
/// recordings. A port of scripts/audio_tools.py's aligner (cost, roman_words, line_keys, align_words,
/// line_starts, heard_between, align_window, find_footing, long_line_starts), the calibrated rule a line passes
/// by (align_book_audio.passes), and the word step of scripts/word_timings.py (heard_in, match_words,
/// place_words, spread). PaathTimingTests checks it against the Python on a fixture
/// (scripts/trials/2026-12-01-kirtan/paath_fixture.py). Plain data in, plain data out: no main actor.
nonisolated enum PaathTiming {
    /// A heard word: its sound key (ASCII letters), and its start and end in seconds.
    struct Heard: Sendable {
        let key: [UInt8]
        let start: Double
        let end: Double
    }

    /// One line's place in the recording. `start` is nil for a line the windowed aligner couldn't place;
    /// `guessed` marks a line the whole-recording aligner spaced between its neighbors.
    struct Place: Equatable, Sendable {
        var start: Double?
        var end: Double?
        var matched: Int
        let words: Int
        var guessed: Bool
    }

    static let goodWord = 0.45      // audio_tools.GOOD_WORD: a matched word counts at this cost or better
    static let bar = 0.45           // import_timings.BAR: a line passes when its heard words match it this well
    static let exactMax = 1500.0    // align_book_audio.EXACT_MAX: the whole-recording aligner up to 25 minutes
    static let pad = 0.25           // word_timings.PAD
    static let minShare = 0.5       // word_timings.MIN_SHARE
    static let minGap = 0.05        // word_timings.MIN_GAP
    static let minWord = 0.15       // word_timings.MIN_WORD

    // MARK: Keys and cost

    /// BaniDB's Roman letters for a line as words, without punctuation or verse numbers (roman_words).
    static func romanWords(_ line: String) -> [String] {
        let s = line.replacingOccurrences(of: "(n)", with: "n", options: .literal)
            .replacingOccurrences(of: "(N)", with: "n", options: .literal)
        return s.split(whereSeparator: \.isWhitespace).map { token in
            String(String.UnicodeScalarView(token.unicodeScalars.filter {
                (0x41...0x5A).contains($0.value) || (0x61...0x7A).contains($0.value) || $0.value == 0x27
            }))
        }.filter { !$0.isEmpty }
    }

    /// A line's sound keys, one per word that has one (line_keys).
    static func lineKeys(_ roman: String) -> [[UInt8]] {
        romanWords(roman).map { Array(SoundKey.soundKey($0).utf8) }.filter { !$0.isEmpty }
    }

    /// The spoken Roman words: those with a letter (word_timings.spoken_roman).
    static func spokenRoman(_ roman: String) -> [String] {
        romanWords(roman).filter { $0.unicodeScalars.contains { (0x41...0x5A).contains($0.value) || (0x61...0x7A).contains($0.value) } }
    }

    private static func isVowel(_ c: UInt8) -> Bool { c == 97 || c == 101 || c == 105 || c == 111 || c == 117 }

    /// Sandhi often adds or drops a, h, m and y, so they cost less to add or drop.
    private static func indel(_ c: UInt8) -> Double { c == 97 || c == 104 || c == 109 || c == 121 ? 0.3 : 1.0 }

    /// Normalized weighted edit distance between two sound keys: 0 the same, 1 unrelated (cost).
    static func cost(_ a: [UInt8], _ b: [UInt8]) -> Double {
        if a.isEmpty || b.isEmpty { return 1 }
        let n = a.count, m = b.count
        var prev = [Double](repeating: 0, count: m + 1)
        for j in 1...m { prev[j] = prev[j - 1] + indel(b[j - 1]) }
        var cur = prev
        for i in 1...n {
            cur[0] = prev[0] + indel(a[i - 1])
            for j in 1...m {
                let s = a[i - 1] == b[j - 1] ? 0.0 : (isVowel(a[i - 1]) && isVowel(b[j - 1]) ? 0.5 : 1.0)
                cur[j] = min(prev[j - 1] + s, prev[j] + indel(a[i - 1]), cur[j - 1] + indel(b[j - 1]))
            }
            swap(&prev, &cur)
        }
        return min(1, prev[m] / Double(max(n, m)))
    }

    // MARK: The whole-recording aligner

    /// Banded word alignment of expected words to heard words: one to one, one to two, two to one
    /// (align_words). Returns, by expected index, the first and last heard index and the cost.
    static func alignWords(_ exp: [(line: Int, key: [UInt8])], _ got: [Heard]) -> [Int: (first: Int, last: Int, cost: Double)] {
        let n = exp.count, m = got.count
        let band = max(250, Int(0.15 * Double(max(n, m))))
        let inf = Double.infinity
        var lo = [Int](repeating: 0, count: n + 1)
        var costs = [[Double]](repeating: [], count: n + 1)
        var moves = [[UInt8]](repeating: [], count: n + 1)   // 1: (1,1) 2: (1,2) 3: (2,1) 4: (1,0) 5: (0,1)
        func get(_ i: Int, _ j: Int) -> Double {
            guard i >= 0, j >= 0 else { return inf }
            let k = j - lo[i]
            return k >= 0 && k < costs[i].count ? costs[i][k] : inf
        }
        for i in 0...n {
            let center = Int(Double(i * m) / Double(max(n, 1)))
            let a = max(0, center - band), b = min(m, center + band)
            lo[i] = a
            costs[i] = [Double](repeating: inf, count: max(0, b - a + 1))
            moves[i] = [UInt8](repeating: 0, count: max(0, b - a + 1))
            guard a <= b else { continue }
            for j in a...b {
                if i == 0 && j == 0 {
                    costs[i][j - a] = 0
                    continue
                }
                var best = inf, how: UInt8 = 0
                if i > 0, j > 0 {
                    let c = get(i - 1, j - 1) + cost(exp[i - 1].key, got[j - 1].key)
                    if c < best { best = c; how = 1 }
                }
                if i > 0, j > 1 {
                    let c = get(i - 1, j - 2) + cost(exp[i - 1].key, got[j - 2].key + got[j - 1].key) + 0.1
                    if c < best { best = c; how = 2 }
                }
                if i > 1, j > 0 {
                    let c = get(i - 2, j - 1) + cost(exp[i - 2].key + exp[i - 1].key, got[j - 1].key) + 0.1
                    if c < best { best = c; how = 3 }
                }
                if i > 0 {
                    let c = get(i - 1, j) + 0.9
                    if c < best { best = c; how = 4 }
                }
                if j > 0 {
                    let c = get(i, j - 1) + 0.7
                    if c < best { best = c; how = 5 }
                }
                if how != 0 {
                    costs[i][j - a] = best
                    moves[i][j - a] = how
                }
            }
        }
        var i = n
        var j = max(0, m - band)
        for jj in max(0, m - band)...m where get(n, jj) < get(n, j) { j = jj }
        var match: [Int: (first: Int, last: Int, cost: Double)] = [:]
        while i > 0 || j > 0 {
            let k = j - lo[i]
            guard k >= 0, k < moves[i].count else { break }
            let (di, dj): (Int, Int)
            switch moves[i][k] {
            case 1: (di, dj) = (1, 1)
            case 2: (di, dj) = (1, 2)
            case 3: (di, dj) = (2, 1)
            case 4: (di, dj) = (1, 0)
            case 5: (di, dj) = (0, 1)
            default: return match
            }
            if di > 0, dj > 0 {
                let c = cost(exp[(i - di)..<i].flatMap(\.key), got[(j - dj)..<j].flatMap(\.key))
                for e in (i - di)..<i { match[e] = (j - dj, j - 1, c) }
            }
            i -= di
            j -= dj
        }
        return match
    }

    /// Every line's place in one recording from its heard words (line_starts). Lines with no matched word are
    /// spaced evenly between their neighbors and marked guessed.
    static func lineStarts(_ romans: [String], _ got: [Heard]) -> [Place] {
        let keys = romans.map(lineKeys)
        let exp = keys.enumerated().flatMap { li, ks in ks.map { (line: li, key: $0) } }
        let match = exp.isEmpty || got.isEmpty ? [:] : alignWords(exp, got)
        let n = romans.count
        var starts = [Double?](repeating: nil, count: n), ends = [Double?](repeating: nil, count: n)
        var matched = [Int](repeating: 0, count: n)
        for k in match.keys.sorted() {
            let (gs, ge, c) = match[k]!
            if c > goodWord { continue }
            let li = exp[k].line
            matched[li] += 1
            if starts[li] == nil { starts[li] = got[gs].start }
            ends[li] = got[ge].end
        }
        let guessed = starts.map { $0 == nil }
        var i = 0
        while i < n {
            guard starts[i] == nil else {
                i += 1
                continue
            }
            var j = i
            while j < n, starts[j] == nil { j += 1 }
            let lo = i > 0 ? (ends[i - 1] ?? 0) : 0
            let hi = j < n ? starts[j]! : ((i > 0 ? ends[i - 1] : nil) ?? lo) + 3.0 * Double(j - i)
            for k in i..<j {
                starts[k] = lo + (hi - lo) * Double(k - i) / Double(j - i)
                ends[k] = lo + (hi - lo) * Double(k - i + 1) / Double(j - i)
            }
            i = j
        }
        return (0..<n).map { Place(start: starts[$0], end: ends[$0], matched: matched[$0], words: keys[$0].count, guessed: guessed[$0]) }
    }

    /// The heard words whose middle falls inside the span, a pad either side, as one key (heard_between).
    static func heardBetween(_ got: [Heard], _ start: Double, _ end: Double, pad: Double = pad) -> [UInt8] {
        got.filter { start - pad <= ($0.start + $0.end) / 2 && ($0.start + $0.end) / 2 <= end + pad }.flatMap(\.key)
    }

    /// The calibrated rule (align_book_audio.passes): at least half the line's words matched, and the words
    /// heard between its start and end match it at `bar` or better and no worse than either neighbor.
    /// `lineKeys` are each line's keys joined.
    static func passes(_ lineKeys: [[UInt8]], _ k: Int, _ place: Place, _ got: [Heard]) -> Bool {
        guard let start = place.start, let end = place.end, place.matched * 2 >= place.words else { return false }
        let heard = heardBetween(got, start, end)
        let c = cost(heard, lineKeys[k])
        var rival = 1.0
        for j in [k - 1, k + 1] where j >= 0 && j < lineKeys.count && lineKeys[j] != lineKeys[k] {
            rival = min(rival, cost(heard, lineKeys[j]))
        }
        return c <= bar && c <= rival
    }

    // MARK: The windowed aligner, for long recordings

    /// One window of heard words against a stretch of expected words that may run past what the window
    /// recites, banded around the pace (align_window). Returns, by expected index, the heard index and cost.
    static func alignWindow(_ exp: [(line: Int, key: [UInt8])], _ got: [Heard], band: Int = 300, rate: Double = 1,
                            freeStart: Int = 0) -> [Int: (heard: Int, cost: Double)] {
        let n = exp.count, m = got.count
        guard n > 0, m > 0 else { return [:] }
        let inf = Double.infinity
        let width = 2 * band + 1
        func first(_ j: Int) -> Int { Int(Double(j) * rate) - band }
        var prev = [Double](repeating: inf, count: width)
        for k in 0..<width {
            let i = first(0) + k
            if i >= 0, i <= n { prev[k] = i <= freeStart ? 0 : 0.9 * Double(i - freeStart) }
        }
        var back: [[UInt8]] = []
        back.reserveCapacity(m)
        for j in 1...m {
            let f = first(j), fp = first(j - 1)
            var row = [Double](repeating: inf, count: width)
            var moves = [UInt8](repeating: 0, count: width)
            let gk = got[j - 1].key
            for k in 0..<width {
                let i = f + k
                if i < 0 || i > n { continue }
                var b = inf, how: UInt8 = 0
                var kp = i - fp                                   // heard word j skipped as noise
                if kp >= 0, kp < width, prev[kp] + 0.7 < b {
                    b = prev[kp] + 0.7
                    how = 1
                }
                kp = i - 1 - fp                                   // expected word i matched by heard word j
                if i > 0, kp >= 0, kp < width, prev[kp] < inf {
                    let c = prev[kp] + cost(exp[i - 1].key, gk)
                    if c < b {
                        b = c
                        how = 2
                    }
                }
                if i > 0, k > 0, row[k - 1] + 0.9 < b {          // expected word i skipped
                    b = row[k - 1] + 0.9
                    how = 3
                }
                row[k] = b
                moves[k] = how
            }
            back.append(moves)
            prev = row
        }
        var k = 0
        for kk in 0..<width where prev[kk] < prev[k] { k = kk }
        guard prev[k] < inf else { return [:] }
        var i = first(m) + k, j = m
        var match: [Int: (heard: Int, cost: Double)] = [:]
        while j > 0 {
            let idx = i - first(j)
            let how = idx >= 0 && idx < width ? back[j - 1][idx] : 0
            switch how {
            case 2:
                match[i - 1] = (j - 1, cost(exp[i - 1].key, got[j - 1].key))
                i -= 1
                j -= 1
            case 1: j -= 1
            case 3: i -= 1
            default: return match
            }
        }
        return match
    }

    /// Where in a stretch of expected words a window's first `head` heard words begin (find_footing): a quick
    /// two-letter overlap every `step` words, then the exact cost on the best eight.
    static func findFooting(_ exp: [(line: Int, key: [UInt8])], _ got: [Heard], head: Int = 40, step: Int = 3) -> Int {
        let heard = got.prefix(head).flatMap(\.key)
        guard !heard.isEmpty, exp.count > head else { return 0 }
        func pairs(_ s: [UInt8]) -> Set<UInt16> {
            s.count < 2 ? [] : Set((0..<(s.count - 1)).map { UInt16(s[$0]) << 8 | UInt16(s[$0 + 1]) })
        }
        let hg = pairs(heard)
        var rough: [(score: Double, at: Int)] = []
        for p in stride(from: 0, through: exp.count - head, by: step) {
            let g = pairs(exp[p..<(p + head)].flatMap(\.key))
            rough.append((Double(hg.intersection(g).count) / Double(max(1, hg.union(g).count)), p))
        }
        let best = rough.sorted { $0.score != $1.score ? $0.score > $1.score : $0.at > $1.at }.prefix(8)
        var pick = best.first!
        var pickCost = cost(heard, exp[pick.at..<(pick.at + head)].flatMap(\.key))
        for b in best.dropFirst() {
            let c = cost(heard, exp[b.at..<(b.at + head)].flatMap(\.key))
            if c < pickCost {
                pick = b
                pickCost = c
            }
        }
        return pick.at
    }

    /// Line places for a long recording, aligned in windows of `window` seconds overlapping by `overlap`
    /// (long_line_starts). Each window gets the stretch of lines from the last line placed, sized by the pace,
    /// which each window's matches refine. `start` is nil for a line it couldn't place.
    static func longLineStarts(_ romans: [String], _ got: [Heard], window: Double = 600, overlap: Double = 60) -> [Place] {
        let keys = romans.map(lineKeys)
        let n = romans.count
        var out = keys.map { Place(start: nil, end: nil, matched: 0, words: $0.count, guessed: false) }
        guard let endTime = got.last?.end else { return out }
        var t0 = 0.0, cur = 0, rate = 1.0
        while t0 < endTime, cur < n {
            let t1 = t0 + window
            let g = got.filter { t0 <= $0.start && $0.start < t1 }
            let last = t1 >= endTime
            if !g.isEmpty {
                let need = Int(Double(g.count) * rate * 1.4) + 60
                var exp: [(line: Int, key: [UInt8])] = []
                var li = max(0, cur - 3)
                while li < n, exp.count < need + 400 {
                    exp += keys[li].map { (line: li, key: $0) }
                    li += 1
                }
                // The window's footing, so a window after a stretch the recognizer missed doesn't start behind.
                let atWord = findFooting(exp, g)
                exp = Array(exp[max(0, atWord - 40)...])
                exp = Array(exp.prefix(need + 80))
                let match = alignWindow(exp, g, band: 300, rate: rate, freeStart: 80)
                let good = match.filter { $0.value.cost <= goodWord }.map { (gi: $0.value.heard, ei: $0.key) }
                    .sorted { $0.gi != $1.gi ? $0.gi < $1.gi : $0.ei < $1.ei }
                let keepUntil = last ? Double.infinity : t1 - overlap
                var furthest: Int?
                for (gi, ei) in good {
                    let line = exp[ei].line
                    let start = g[gi].start, end = g[gi].end
                    if start >= keepUntil { continue }            // the next window places it, with more context
                    if out[line].start == nil || start < out[line].start! { out[line].start = start }
                    out[line].end = out[line].end.map { max($0, end) } ?? end
                    out[line].matched += 1
                    furthest = max(furthest ?? line, line)
                }
                if good.count >= 20 {
                    let (g0, e0) = good[0], (g1, e1) = good[good.count - 1]
                    if g1 > g0 { rate = min(3, max(0.3, 0.5 * rate + 0.5 * Double(e1 - e0) / Double(g1 - g0))) }
                }
                if let furthest { cur = max(cur, furthest + 1) }
            }
            t0 = t1 - overlap
        }
        return out
    }

    // MARK: A whole recording, as align_book_audio times one

    static let minHeard = 0.25      // calibrate_timing.MIN_HEARD: a recognizer that heard less isn't used
    /// The whole-recording aligner's grid, beyond which a try is skipped: about 100 MB. That's about 40 minutes
    /// of paath; longer recordings get the windowed aligner only.
    static let maxCells = 11_000_000

    /// Each line's start when it lights, else nil (align_book_audio.lit_starts with one recognizer): placed by
    /// the windowed aligner, or the whole-recording one when `whole`; lit when it passes the calibrated rule,
    /// and the words heard are at least `minHeard` of those expected up to the last line that passes; then only
    /// the longest run whose starts rise with the text.
    static func litStarts(_ romans: [String], _ got: [Heard], whole: Bool) -> [Double?] {
        guard !got.isEmpty else { return romans.map { _ in nil } }
        let places = whole ? lineStarts(romans, got) : longLineStarts(romans, got)
        let keys = romans.map(lineKeys)
        let joined = keys.map { $0.flatMap { $0 } }
        let ok = romans.indices.map { passes(joined, $0, places[$0], got) }
        let last = ok.lastIndex(of: true) ?? -1
        let expected = last < 0 ? 0 : keys[0...last].reduce(0) { $0 + $1.count }
        guard Double(got.count) >= minHeard * Double(expected) else { return romans.map { _ in nil } }
        return inOrder(romans.indices.map { ok[$0] ? places[$0].start : nil })
    }

    /// Keeps the longest run of lit lines whose starts rise with the text, and darks the rest (in_order).
    static func inOrder(_ starts: [Double?]) -> [Double?] {
        let lit = starts.enumerated().compactMap { k, s in s.map { (k: k, start: $0) } }
        var tails: [Double] = [], tailAt: [Int] = [], back = [Int?](repeating: nil, count: lit.count)
        for (n, item) in lit.enumerated() {
            var lo = 0, hi = tails.count
            while lo < hi {
                let mid = (lo + hi) / 2
                if tails[mid] < item.start { lo = mid + 1 } else { hi = mid }
            }
            back[n] = lo > 0 ? tailAt[lo - 1] : nil
            if lo == tails.count {
                tails.append(item.start)
                tailAt.append(n)
            } else {
                tails[lo] = item.start
                tailAt[lo] = n
            }
        }
        var keep = Set<Int>()
        var n = tailAt.last
        while let i = n {
            keep.insert(lit[i].k)
            n = back[i]
        }
        return starts.enumerated().map { keep.contains($0.offset) ? $0.element : nil }
    }

    /// Timing rows from the lit starts (align_book_audio.entries): flag 0 lights; the dark lines between lit
    /// ones (flag 1) share the time around them by words, so the highlight goes off there and a tap has somewhere
    /// to play. With `head`, so do the lines before the first lit one, from 0:00. Starts rise; each row ends at
    /// the next start, at most two minutes on.
    static func entries(_ words: [Int], _ starts: [Double?], duration: Double, head: Bool) -> [(line: Int, start: Double, end: Double, flag: Int)] {
        let lit = starts.indices.filter { starts[$0] != nil }
        var timed: [(line: Int, start: Double, flag: Int)] = []
        func share(_ first: Int, _ last: Int, _ t0: Double, _ t1: Double, _ flagFirst: Int) {
            let weights = (first...last).map { max(1, words[$0]) }
            let total = Double(weights.reduce(0, +))
            var t = t0
            for (j, w) in zip(first...last, weights) {
                timed.append((j, round2(t), j == first ? flagFirst : 1))
                t += (t1 - t0) * Double(w) / total
            }
        }
        guard let firstLit = lit.first, let z = lit.last else { return [] }
        if head, firstLit > 0 { share(0, firstLit - 1, 0, starts[firstLit]!, 1) }
        for (a, b) in zip(lit, lit.dropFirst()) { share(a, b - 1, starts[a]!, starts[b]!, 0) }
        timed.append((z, starts[z]!, 0))
        // Starts must rise: dark lines with no time of their own give way to the lit lines.
        var rising: [(line: Int, start: Double, flag: Int)] = []
        for entry in timed {
            if let previous = rising.last, entry.start <= previous.start {
                if entry.flag == 1 { continue }
                while let p = rising.last, p.flag == 1, entry.start <= p.start { rising.removeLast() }
                if let p = rising.last, entry.start <= p.start { continue }
            }
            rising.append(entry)
        }
        return rising.enumerated().map { n, e in
            let next = n + 1 < rising.count ? rising[n + 1].start : duration
            return (e.line, e.start, min(next, e.start + 120), e.flag)
        }
    }

    /// A family recording's timing rows, rounded as the timing files are (FamilyVoiceTimer, family-voice-spec
    /// F1): lit_starts on three tries, keeping the one that lights the most lines (the first on a tie): the
    /// windowed aligner on every line; the whole-recording aligner on the lines up to the last one the windowed
    /// pass lit; the whole-recording aligner on every line. Lines the reciter never said (a length the family
    /// doesn't recite) wreck the whole-recording aligner but not the windowed one, and the windowed one loses
    /// lines on long recordings that the whole-recording one keeps (trial checks, Dec 1). Then entries.
    static func familyRows(_ romans: [String], _ got: [Heard], duration: Double) -> [(line: Int, start: Double, end: Double, flag: Int)] {
        var best = litStarts(romans, got, whole: false)
        func count(_ s: [Double?]) -> Int { s.lazy.filter { $0 != nil }.count }
        func affordable(_ n: Int) -> Bool {
            let words = romans.prefix(n).reduce(0) { $0 + lineKeys($1).count }
            let band = max(250, Int(0.15 * Double(max(words, got.count))))
            return words * (2 * band + 1) <= maxCells
        }
        var tries: [Int] = []
        if let last = best.lastIndex(where: { $0 != nil }), last + 1 < romans.count { tries.append(last + 1) }
        tries.append(romans.count)
        for n in tries where affordable(n) {
            let again = litStarts(Array(romans.prefix(n)), got, whole: true) + [Double?](repeating: nil, count: romans.count - n)
            if count(again) > count(best) { best = again }
        }
        let words = romans.map { lineKeys($0).count }
        return entries(words, best, duration: duration, head: true).map { ($0.line, round2($0.start), round2($0.end), $0.flag) }
    }

    static func round2(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    // MARK: Word starts

    /// The heard words whose middle falls inside the line, a pad either side (word_timings.heard_in).
    static func heardIn(_ got: [Heard], _ start: Double, _ end: Double) -> [Heard] {
        got.filter { start - pad <= ($0.start + $0.end) / 2 && ($0.start + $0.end) / 2 <= end + pad }
    }

    /// Each word's heard start, or nil (match_words). Two words matched to one heard word share it, so the
    /// second gets nil.
    static func matchWords(_ words: [String], _ heard: [Heard]) -> [Double?] {
        let exp = words.map { (line: 0, key: Array(SoundKey.soundKey($0).utf8)) }
        var starts = [Double?](repeating: nil, count: words.count)
        guard !heard.isEmpty, exp.contains(where: { !$0.key.isEmpty }) else { return starts }
        let match = alignWords(exp, heard)
        var lastHeard: Int?
        for k in words.indices {
            guard let (gs, _, c) = match[k], !exp[k].key.isEmpty, c <= goodWord, gs != lastHeard else { continue }
            starts[k] = heard[gs].start
            lastHeard = gs
        }
        return starts
    }

    /// Every word's start, and how many of words 2 to n were placed from hearing (place_words): word 1 at the
    /// line's start, a matched word where it was heard when that's in order and inside the line, the rest
    /// between their neighbors by length in letters.
    static func placeWords(_ words: [String], _ heardStarts: [Double?], _ start: Double, _ end: Double) -> (starts: [Double], heard: Int) {
        let n = words.count
        var out = [Double?](repeating: nil, count: n)
        out[0] = start
        var prev = start, heard = 0
        for k in 1..<max(1, n) {
            if let s = heardStarts[k], prev + minGap <= s, s <= end - minGap {
                out[k] = s
                prev = s
                heard += 1
            }
        }
        let weight = words.map { w in max(1, w.unicodeScalars.filter { (0x41...0x5A).contains($0.value) || (0x61...0x7A).contains($0.value) }.count) }
        var k = 0
        while k < n {
            if out[k] != nil {
                k += 1
                continue
            }
            let a = k - 1
            var b = k
            while b < n, out[b] == nil { b += 1 }
            let lo = out[a]!, hi = b < n ? out[b]! : end
            let total = weight[a..<b].reduce(0, +)
            for j in k..<b {
                out[j] = lo + (hi - lo) * Double(weight[a..<j].reduce(0, +)) / Double(total)
            }
            k = b
        }
        return (out.map { $0! }, heard)
    }

    /// Keeps every word lit at least `gap` seconds, word 1 staying at the line's start (spread). Nil when the
    /// line is too short to give each word that long.
    static func spread(_ starts: [Double], _ end: Double, gap: Double = minWord) -> [Double]? {
        let n = starts.count
        if end - starts[0] < Double(n) * gap { return nil }
        var out = starts
        for k in 1..<max(1, n) { out[k] = max(out[k], out[k - 1] + gap) }
        var limit = end - gap
        for k in stride(from: n - 1, to: 0, by: -1) {
            out[k] = min(out[k], limit)
            limit = out[k] - gap
        }
        return out
    }

    /// A lit line's word starts from one recognizer's words, or nil when it should light as a whole line
    /// (word_timings.time_entry with one recognizer). `words` are its spoken Roman words, two or more.
    static func wordStarts(_ words: [String], _ start: Double, _ end: Double, _ got: [Heard]) -> [Double]? {
        guard words.count >= 2 else { return nil }
        let (placed, heard) = placeWords(words, matchWords(words, heardIn(got, start, end)), start, end)
        return Double(heard) >= minShare * Double(words.count - 1) ? spread(placed, end) : nil
    }
}
