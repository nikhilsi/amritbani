import Foundation

/// Learn (#645, docs/learn-spec.md): marks each word of a line a learner recited. The line's spoken Roman words go
/// to sound keys, as the timing's do, and are aligned with what the kirtan model heard, strictly: one heard word
/// can't stand for two expected words, so a skipped word can't hide in its neighbor. A word is Right at a cost of
/// `bar` or less (the Mac trial, scripts/trials/2026-12-01-learn: 90% of correct words Right, 88% of wrong words
/// and 97% of skipped words caught). Words the model can't hear in the voice's own line are Not checked and never
/// count against the learner. LearnScorerTests checks the alignment against the trial's Python.
nonisolated enum LearnScorer {
    enum Mark: Equatable, Sendable {
        case right
        case slipped
        /// Not heard at all: the learner left it out.
        case skipped
        case notChecked
    }

    enum Tip: Equatable, Sendable {
        case skipped(Int)
        case slipped(Int)
        case endedEarly
        case allRight
        /// The take had no words in it.
        case nothingHeard
        /// None of the line's words can be checked: nothing to mark, and the line can't be learned this way.
        case cantCheck
    }

    /// Tuned on the Mac trial; Nikhil's takes on the iPhone tune it again (L7).
    static let bar = 0.45

    /// Each expected word's cost against the heard words, or nil when no heard word was matched to it
    /// (learn_trial.align_strict): one to one, one expected word heard as two pieces, or skipped either way.
    static func costs(_ expected: [[UInt8]], _ heard: [[UInt8]]) -> [Double?] {
        let n = expected.count, m = heard.count
        guard n > 0 else { return [] }
        guard m > 0 else { return expected.map { _ in nil } }
        let inf = Double.infinity
        var d = [[Double]](repeating: [Double](repeating: inf, count: m + 1), count: n + 1)
        var how = [[UInt8]](repeating: [UInt8](repeating: 0, count: m + 1), count: n + 1)   // 1 (1,1) 2 (1,2) 3 (1,0) 4 (0,1)
        d[0][0] = 0
        for i in 0...n {
            for j in 0...m where i > 0 || j > 0 {
                var best = inf, move: UInt8 = 0
                if i > 0, j > 0 {
                    let c = d[i - 1][j - 1] + PaathTiming.cost(expected[i - 1], heard[j - 1])
                    if c < best { best = c; move = 1 }
                }
                if i > 0, j > 1 {
                    let c = d[i - 1][j - 2] + PaathTiming.cost(expected[i - 1], heard[j - 2] + heard[j - 1]) + 0.1
                    if c < best { best = c; move = 2 }
                }
                if i > 0 {
                    let c = d[i - 1][j] + 0.9
                    if c < best { best = c; move = 3 }
                }
                if j > 0 {
                    let c = d[i][j - 1] + 0.7
                    if c < best { best = c; move = 4 }
                }
                d[i][j] = best
                how[i][j] = move
            }
        }
        var out = [Double?](repeating: nil, count: n)
        var i = n, j = m
        while i > 0 || j > 0 {
            switch how[i][j] {
            case 1:
                out[i - 1] = PaathTiming.cost(expected[i - 1], heard[j - 1])
                i -= 1; j -= 1
            case 2:
                out[i - 1] = PaathTiming.cost(expected[i - 1], heard[j - 2] + heard[j - 1])
                i -= 1; j -= 2
            case 3: i -= 1
            case 4: j -= 1
            default: return out
            }
        }
        return out
    }

    /// The line's spoken Roman words as sound keys.
    static func keys(_ words: [String]) -> [[UInt8]] { words.map { Array(SoundKey.soundKey($0).utf8) } }

    /// The heard words as sound keys, empty ones dropped.
    static func heardKeys(_ words: [KirtanDecoder.Word]) -> [[UInt8]] {
        words.map { Array(SoundKey.key($0.text).utf8) }.filter { !$0.isEmpty }
    }

    /// The words the model can't hear reliably in the voice's own recitation of the line.
    static func notChecked(_ words: [String], reference: [KirtanDecoder.Word]) -> Set<Int> {
        let c = costs(keys(words), heardKeys(reference))
        return Set(c.indices.filter { (c[$0] ?? 1) > bar })
    }

    /// Each word's mark, and the one tip for this try, in GitaVani's order (ChantScorer): nothing heard; a skipped
    /// word, then a slipped one, before the words a short take never reached; then a take that stopped short; then
    /// all right, which needs at least one word checked and right (review finding 1).
    static func score(_ words: [String], heard: [KirtanDecoder.Word], notChecked: Set<Int>) -> (marks: [Mark], tip: Tip) {
        let heardKeys = heardKeys(heard)
        let c = costs(keys(words), heardKeys)
        let marks: [Mark] = words.indices.map { k in
            if notChecked.contains(k) { return .notChecked }
            guard let cost = c[k] else { return .skipped }
            return cost <= bar ? .right : .slipped
        }
        let checked = marks.indices.filter { marks[$0] != .notChecked }
        if heardKeys.isEmpty { return (marks, .nothingHeard) }
        if checked.isEmpty { return (marks, .cantCheck) }
        // The words a take that stopped short never reached: the last checked ones, all skipped.
        let tail = Set(checked.reversed().prefix { marks[$0] == .skipped })
        if let k = checked.first(where: { marks[$0] == .skipped && !tail.contains($0) }) { return (marks, .skipped(k)) }
        if let k = checked.first(where: { marks[$0] == .slipped }) { return (marks, .slipped(k)) }
        if tail.count >= 2, tail.count < checked.count { return (marks, .endedEarly) }
        if let k = tail.min() { return (marks, .skipped(k)) }
        return (marks, .allRight)
    }

    /// The first letter of each Gurmukhi word, without its vowel signs, for the take from memory.
    static func firstLetters(_ gurmukhi: String) -> String {
        gurmukhi.split(separator: " ").compactMap { word in
            word.unicodeScalars.first { (0x0A05...0x0A39).contains($0.value) || (0x0A59...0x0A5E).contains($0.value) || (0x0A72...0x0A74).contains($0.value) }
                .map { String(Character($0)) }
        }.joined(separator: " ")
    }
}
