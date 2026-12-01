import Foundation

/// data/app/kirtan.json: Listen's search data (#689), one entry per book line with sound keys, in book order:
/// its line ID, its shabad and its words as sound keys separated by spaces. scripts/build_app_data.py makes
/// it with the same keys the Mac kirtan trials searched.
nonisolated struct KirtanIndexFile: Decodable {
    let ids: [Int]
    let s: [Int]
    let w: [String]
}

/// Finds the shabad from words heard in kirtan (#689, docs/listen-spec.md). A port of
/// scripts/trials/2026-12-01-kirtan/search.py, which is Kirtan Saathi's method (MIT) over the pipeline's
/// sound keys:
/// 1. Letter triples of what was heard, each weighted by how rare it is, pick the 300 best lines.
///    Triples in more than 4% of lines are ignored.
/// 2. Their shabads, the first 80, are the candidates.
/// 3. Each candidate is checked by a local alignment against its own text. The alignment may jump back to
///    the start of any line or word, so repeats and returns to the rahao are explained. A shabad of more
///    than 48 lines is checked on the 8 lines around each candidate line.
/// 4. A shabad scores the share of what was heard that its text explains.
/// Plain Swift, so the tests can run it against the Python's answers.
/// Immutable once built, so Listen can search off the main thread.
nonisolated final class KirtanSearch: @unchecked Sendable {
    struct Result: Equatable {
        let shabad: Int
        let score: Double
        /// The line where the best alignment ends: the line being sung most recently.
        let lineId: Int
    }

    static let candidateLines = 300, candidateShabads = 80, maxRefLines = 48, neighborhood = 8
    static let maxDocumentShare = 0.04
    static let restartLine = 0.8, restartWord = 2.0, queryFloor = 10.0
    /// A shabad is "likely" when it leads the second by more than this (README part 4: about 97% right).
    static let likelyLead = 0.10

    private let ids: [Int]
    private let shabadOf: [Int]
    private let words: [[[Int]]]          // per line, per word, letter codes 0 to 25
    private let postings: [Int: [Int32]]   // letter triple -> lines that have it
    private let idf: [Int: Double]
    private let common: Set<Int>
    private let linesOf: [Int: [Int]]      // shabad -> its lines, in order

    init(_ file: KirtanIndexFile) {
        ids = file.ids
        shabadOf = file.s
        var words: [[[Int]]] = []
        var postings: [Int: [Int32]] = [:]
        var linesOf: [Int: [Int]] = [:]
        words.reserveCapacity(file.w.count)
        for (i, line) in file.w.enumerated() {
            let ws = line.split(separator: " ").map { Self.codes(String($0)) }
            words.append(ws)
            var seen = Set<Int>()
            for t in Self.triples(ws.flatMap { $0 }) where seen.insert(t).inserted {
                postings[t, default: []].append(Int32(i))
            }
            linesOf[file.s[i], default: []].append(i)
        }
        let n = Double(file.w.count)
        var idf: [Int: Double] = [:]
        var common = Set<Int>()
        for (t, p) in postings {
            idf[t] = log(n / Double(p.count))
            if Double(p.count) > Self.maxDocumentShare * n { common.insert(t) }
        }
        self.words = words
        self.postings = postings
        self.idf = idf
        self.common = common
        self.linesOf = linesOf
    }

    /// The three best shabads for these heard words (each a sound key), best first. Empty when too little
    /// was heard to search.
    func find(_ heard: [String], top: Int = 3) -> [Result] {
        let q = heard.flatMap { Self.codes($0) }
        guard q.count >= 3 else { return [] }
        var score: [Int32: Double] = [:]
        for t in Set(Self.triples(q)) where !common.contains(t) {
            guard let w = idf[t], let lines = postings[t] else { continue }
            for i in lines { score[i, default: 0] += w }
        }
        // Rounded, then ties by book order, so the candidates don't depend on the order the sums were added in;
        // search.py does the same.
        let candidates = score.map { (line: Int($0.key), rank: ($0.value * 1e9).rounded(.toNearestOrEven)) }
            .sorted { $0.rank != $1.rank ? $0.rank > $1.rank : $0.line < $1.line }
            .prefix(Self.candidateLines).map(\.line)
        var shabads: [Int] = []
        for i in candidates where !shabads.contains(shabadOf[i]) {
            shabads.append(shabadOf[i])
            if shabads.count >= Self.candidateShabads { break }
        }
        let querySelf = max(Self.queryFloor, q.reduce(0.0) { $0 + Self.selfScore[$1] })
        var ranked: [Result] = []
        for s in shabads {
            var lines = linesOf[s] ?? []
            if lines.count > Self.maxRefLines {
                let hits = candidates.filter { shabadOf[$0] == s }
                let keep = Set(hits.flatMap { ($0 - Self.neighborhood)...($0 + Self.neighborhood) })
                lines = lines.filter { keep.contains($0) }
            }
            let (best, endLine) = align(q, lines: lines)
            ranked.append(Result(shabad: s, score: best / querySelf, lineId: ids[endLine ?? lines.first ?? 0]))
        }
        ranked.sort { $0.score != $1.score ? $0.score > $1.score : $0.shabad > $1.shabad }
        return Array(ranked.prefix(top))
    }

    /// Heard words to the keys the search takes: each word's sound key, empty keys dropped, and a word held
    /// over and over (a sung syllable) kept at most twice in a row, as the trials did (trial.heard_words).
    static func heardKeys(_ words: [String]) -> [String] {
        var keys: [String] = []
        for w in words {
            let k = SoundKey.key(w)
            guard !k.isEmpty else { continue }
            if keys.count >= 2, keys[keys.count - 1] == k, keys[keys.count - 2] == k { continue }
            keys.append(k)
        }
        return keys
    }

    /// The lead of the first result over the second: the "likely" test.
    static func lead(_ results: [Result]) -> Double {
        guard let first = results.first else { return 0 }
        return first.score - (results.count > 1 ? results[1].score : 0)
    }

    // MARK: Alignment

    /// The best local alignment score of the query against these lines, with jumps back to a line start
    /// (restartLine) or a word start (restartWord), and the line where that best alignment ends.
    private func align(_ q: [Int], lines: [Int]) -> (Double, Int?) {
        var ref: [Int] = [], restart: [Double] = [], lineAt: [Int] = []
        for i in lines {
            for (wn, w) in words[i].enumerated() {
                for (k, c) in w.enumerated() {
                    ref.append(c)
                    restart.append(k == 0 ? (wn == 0 ? Self.restartLine : Self.restartWord) : .infinity)
                    lineAt.append(i)
                }
            }
        }
        let n = ref.count
        guard n > 0 else { return (0, nil) }
        var cum = [Double](repeating: 0, count: n + 1)        // cumulative gap cost along the reference
        for j in 0..<n { cum[j + 1] = cum[j] + Self.gap[ref[j]] }
        var hPrev = [Double](repeating: 0, count: n + 1)
        var h = [Double](repeating: 0, count: n + 1)
        var rPrev = 0.0, best = 0.0, bestAt = -1
        for qc in q {
            let row = qc * 26
            let gapQ = Self.gap[qc]
            h[0] = 0
            for j in 0..<n {
                let sub = Self.sub[row + ref[j]]
                var c = max(hPrev[j] + sub, hPrev[j + 1] + gapQ, 0)
                c = max(c, rPrev - restart[j] + sub)                 // jump back to a line or word start
                h[j + 1] = c
            }
            // A skipped reference letter costs its gap: h[j] = max over k <= j of h[k] + the gaps between.
            var run = -Double.infinity, rowBest = -Double.infinity, rowAt = 0
            for j in 0...n {
                run = max(run, h[j] - cum[j])
                h[j] = run + cum[j]
                if h[j] > rowBest { rowBest = h[j]; rowAt = j }
            }
            rPrev = rowBest
            if rowBest > best { best = rowBest; bestAt = rowAt }
            swap(&hPrev, &h)
        }
        return (best, bestAt > 0 ? lineAt[bestAt - 1] : nil)
    }

    // MARK: Letters and scores (Kirtan Saathi's align.ts)

    static func codes(_ key: String) -> [Int] {
        key.unicodeScalars.compactMap { (0x61...0x7A).contains($0.value) ? Int($0.value - 0x61) : nil }
    }

    static func triples(_ c: [Int]) -> [Int] {
        guard c.count >= 3 else { return [] }
        return (0...(c.count - 3)).map { c[$0] * 676 + c[$0 + 1] * 26 + c[$0 + 2] }
    }

    private static let vowels: Set<Int> = Set("aeiou".unicodeScalars.map { Int($0.value - 0x61) })
    static let gap: [Double] = (0..<26).map { vowels.contains($0) ? -0.25 : -0.6 }
    static let selfScore: [Double] = (0..<26).map { vowels.contains($0) ? 0.5 : 1.0 }
    static let sub: [Double] = {
        var t = [Double](repeating: 0, count: 26 * 26)
        for a in 0..<26 {
            for b in 0..<26 {
                let va = vowels.contains(a), vb = vowels.contains(b)
                t[a * 26 + b] = a == b ? (va ? 0.5 : 1.0) : va != vb ? -0.55 : (va ? -0.25 : -0.55)
            }
        }
        // The sound keys already fold aspiration and most spelling; these are the sung confusions left.
        for (x, y) in [("b", "p"), ("k", "g"), ("c", "j"), ("t", "d"), ("b", "v"), ("r", "d"), ("y", "j"),
                       ("n", "m"), ("e", "i"), ("o", "u")] {
            let a = Int(x.unicodeScalars.first!.value - 0x61), b = Int(y.unicodeScalars.first!.value - 0x61)
            let s = vowels.contains(a) ? 0.15 : 0.4
            t[a * 26 + b] = s
            t[b * 26 + a] = s
        }
        return t
    }()
}
