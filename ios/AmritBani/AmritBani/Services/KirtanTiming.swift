import Foundation

/// Times a recording of one shabad, kirtan included (#804, docs/record-shabad-spec.md R1). The port of
/// scripts/kirtan_timing.py, which explains the method; the tests check it gives the same rows.
///
/// The kirtan model scores every letter piece 25 times a second. The shabad is known, so the best path through its
/// own pieces is found (a Viterbi search). It can stay, go on, or go from the end of any word to the start of any
/// line or word at a cost, since kirtan repeats lines and goes back to the rahao. A filler stands for instruments,
/// talk and anything else that isn't in the shabad. Plain Swift, so the tests can run it.
nonisolated enum KirtanTiming {
    static let frame = 0.04                 // seconds a frame of the model's scores lasts
    static let next = 1.0, line = 3.0, word = 6.0, filler = 0.7   // what moving costs, in log-probability
    static let dark = 20.0, least = 1.0     // seconds
    static let clear = -0.7                 // a piece is clearly heard within this of the model's best guess
    static let heard = 7, share = 0.4       // pieces clearly heard for a line to light, or this share of a short line
    private static let low = -1e9
    /// The path's memory at most: 20 minutes of the longest shabads (400 lines), hours of an ordinary one.
    /// A recording past it plays without its lines lit.
    static let maxBytes = 150_000_000

    // MARK: The shabad's words, as the model's letter pieces

    /// The model's pieces by their characters. By character code, not by String: Swift counts two spellings of one
    /// letter as equal, and the model has them as different pieces.
    typealias Pieces = [[UInt32]: Int]

    static func index(_ vocab: [String]) -> Pieces {
        Dictionary(vocab.enumerated().map { (Array($1.unicodeScalars.map(\.value)), $0) }, uniquingKeysWith: { _, b in b })
    }

    /// A line's spoken words, counted as the reader counts them, so the n-th word time is the n-th word.
    static func spoken(_ gurmukhi: String) -> [String] {
        let words = gurmukhi.split(separator: " ").map(String.init)
        return ReaderLogic.spokenWordIndices(words, script: .gurmukhi).map { words[$0] }
    }

    /// A word as pieces, the longest first. Characters the model doesn't have are left out. The text has ਸ਼ as one
    /// character and the model as two, the letter and its dot, so the word is taken apart first.
    static func pieces(_ word: String, _ index: Pieces) -> [Int] {
        var s = [0x2581] + word.decomposedStringWithCanonicalMapping.unicodeScalars.map(\.value).filter { (0x0A01...0x0A75).contains($0) }
        var out: [Int] = []
        while !s.isEmpty {
            if let k = (1...s.count).reversed().first(where: { index[Array(s[..<$0])] != nil }) {
                out.append(index[Array(s[..<k])]!)
                s.removeFirst(k)
            } else {
                s.removeFirst()
            }
        }
        return out
    }

    // MARK: The path

    struct Step: Equatable {
        let frame: Int
        let piece: Int
        let clear: Bool
    }

    /// The path, found frame by frame, so a long recording's scores are never held at once.
    final class Tracker {
        private let blank: Int
        private(set) var piece: [Int] = []
        private(set) var line: [Int] = []
        private(set) var word: [Int] = []
        private var jump: [Double] = [], step: [Double] = []
        private var ends: [Bool] = [], same: [Bool] = []
        /// Pieces in each line, and spoken words in each line.
        private(set) var size: [Int] = []
        let words: [Int]
        private var on: [Double], off: [Double], fil = 0.0
        private var newOn: [Double], newOff: [Double]
        /// For each frame, half a byte a piece: two bits for how it was reached, one for how the blank after it
        /// was, one for whether it was clearly heard. Then where a jump came from, and where the filler did.
        private var codes: [UInt8] = []
        private var sources: [Int32] = [], fillerSources: [Int32] = []
        private let stride: Int
        private(set) var tooLong = false

        /// `lines`: each line's words, each word's pieces.
        init(_ lines: [[[Int]]], blank: Int) {
            self.blank = blank
            words = lines.map(\.count)
            for (li, lineWords) in lines.enumerated() {
                let first = piece.count
                for (wn, ids) in lineWords.enumerated() {
                    for (k, p) in ids.enumerated() {
                        let newLine = piece.count == first
                        same.append(piece.last == p)
                        step.append(newLine ? KirtanTiming.next : 0)
                        jump.append(newLine ? KirtanTiming.line : k == 0 ? KirtanTiming.word : .infinity)
                        piece.append(p)
                        line.append(li)
                        word.append(wn)
                        ends.append(k == ids.count - 1)
                    }
                }
                size.append(piece.count - first)
            }
            on = Array(repeating: low, count: piece.count)
            off = on
            newOn = on
            newOff = on
            stride = (piece.count + 1) / 2
        }

        /// Room for this many frames, so a long recording doesn't take twice its memory while it grows.
        func expect(frames: Int) {
            let n = min(frames, stride > 0 ? KirtanTiming.maxBytes / stride : 0)
            codes.reserveCapacity(n * stride)
            sources.reserveCapacity(n)
            fillerSources.reserveCapacity(n)
        }

        /// One frame of log-probabilities, a value per piece.
        func feed(_ e: UnsafeBufferPointer<Float>) {
            let m = piece.count
            guard m > 0, !tooLong else { return }
            guard codes.count + stride <= KirtanTiming.maxBytes else {
                tooLong = true
                codes = []
                return
            }
            let top = Double(e.max() ?? 0), silence = Double(e[blank])
            // The best word end to leave from.
            var be = 0, bv = low * 2
            for j in 0..<m where ends[j] {
                let v = max(on[j], off[j])
                if v > bv { be = j; bv = v }
            }
            let from = on[be] >= off[be] ? be : m + be
            let staysOut = fil >= bv
            let leave = staysOut ? fil : bv
            let at = codes.count
            codes.append(contentsOf: repeatElement(0, count: stride))
            for j in 0..<m {
                let s = Double(e[piece[j]])
                var best = on[j], code: UInt8 = 0
                if j > 0 {
                    let b = off[j - 1] - step[j]
                    if b > best { best = b; code = 1 }
                    if !same[j] {
                        let c = on[j - 1] - step[j]
                        if c > best { best = c; code = 2 }
                    }
                }
                let d = leave - jump[j]
                if d > best { best = d; code = 3 }
                newOn[j] = best + s
                if on[j] > off[j] {
                    newOff[j] = on[j] + silence
                    code |= 4
                } else {
                    newOff[j] = off[j] + silence
                }
                if s - top >= KirtanTiming.clear { code |= 8 }
                codes[at + j / 2] |= j % 2 == 0 ? code : code << 4
            }
            sources.append(Int32(bv >= fil ? from : 2 * m))
            fillerSources.append(Int32(staysOut ? 2 * m : from))
            fil = leave + top - KirtanTiming.filler
            swap(&on, &newOn)
            swap(&off, &newOff)
        }

        /// Every frame spent on a piece, in time order.
        func path() -> [Step] {
            let m = piece.count
            guard m > 0, !codes.isEmpty else { return [] }
            var s = 0, best = low * 2
            for (j, v) in (on + off + [fil]).enumerated() where v > best { s = j; best = v }
            var out: [Step] = []
            for t in Swift.stride(from: sources.count - 1, through: 0, by: -1) {
                if s == 2 * m {
                    s = Int(fillerSources[t])
                    continue
                }
                let j = s >= m ? s - m : s
                let byte = codes[t * stride + j / 2]
                let code = j % 2 == 0 ? byte & 15 : byte >> 4
                if s >= m {
                    if code & 4 != 0 { s = j }
                } else {
                    out.append(Step(frame: t, piece: j, clear: code & 8 != 0))
                    switch code & 3 {
                    case 1: s = m + j - 1
                    case 2: s = j - 1
                    case 3: s = Int(sources[t])
                    default: break
                    }
                }
            }
            return out.reversed()
        }
    }

    // MARK: Rows, as the player takes them

    /// [line, start, end, flag, word 2's start, ...] in time order, lines counted from 0. A line sung again is
    /// another row, and so is one whose words go back. Flag 1 is dark.
    static func rows(_ t: Tracker, duration: Double) -> [[Double]] {
        func seconds(_ f: Int) -> Double { Double(f) * frame }
        var runs: [[Step]] = []
        for step in t.path() {
            if let last = runs.last?.last, t.line[last.piece] == t.line[step.piece], seconds(step.frame - last.frame) <= dark {
                runs[runs.count - 1].append(step)
            } else {
                runs.append([step])
            }
        }
        struct Pass {
            let line: Int
            var words: [(word: Int, frame: Int)]
            var last: Int
        }
        var passes: [Pass] = []
        for r in runs {
            let size = t.size[t.line[r[0].piece]]
            let clearly = Set(r.lazy.filter(\.clear).map(\.piece)).count
            guard seconds(r[r.count - 1].frame - r[0].frame) >= least,
                  clearly >= min(heard, Int((share * Double(size)).rounded(.up))) else { continue }
            var before: Int?
            for s in r {
                if let before, s.piece >= before {
                    if t.word[s.piece] != t.word[before] { passes[passes.count - 1].words.append((t.word[s.piece], s.frame)) }
                    passes[passes.count - 1].last = s.frame
                } else {                                        // the start of a run, or the words go back
                    passes.append(Pass(line: t.line[s.piece], words: [(t.word[s.piece], s.frame)], last: s.frame))
                }
                before = s.piece
            }
        }
        var out: [[Double]] = []
        for (i, p) in passes.enumerated() {
            let start = seconds(p.words[0].frame)
            let end = i + 1 < passes.count ? seconds(passes[i + 1].words[0].frame) : duration
            let goesDark = end - seconds(p.last) > dark
            let litEnd = goesDark ? seconds(p.last) + 1 : end
            var starts: [Double] = [], k = 0
            for w in 0..<t.words[p.line] {
                // A word not sung in this pass: with the next one that was, or at the end, so it never lights.
                while k < p.words.count, p.words[k].word < w { k += 1 }
                starts.append(k < p.words.count ? seconds(p.words[k].frame) : litEnd)
            }
            out.append([Double(p.line), round2(start), round2(litEnd), 0] + starts.dropFirst().map(round2))
            if goesDark { out.append([Double(p.line), round2(litEnd), round2(end), 1]) }
        }
        return out
    }

    private static func round2(_ x: Double) -> Double { (x * 100 + 0.5).rounded(.down) / 100 }
}
