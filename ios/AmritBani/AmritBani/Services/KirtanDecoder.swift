import Foundation

/// Turns the kirtan model's output into Gurmukhi words (#689, Listen). The model scores 256 letter pieces
/// plus a blank every 40 ms or so. Greedy CTC: take the best piece per frame, drop a piece that repeats the
/// frame before and drop the blank, then join the pieces into words; a piece starting with "▁" starts a new
/// word. The same as kirtan_model.transcribe in the Mac trials. Plain Swift, so the tests can run it.
nonisolated enum KirtanDecoder {
    struct Word: Equatable {
        let text: String
        let start: Double
        let end: Double
    }

    /// Words from the best piece of each frame. `best` holds one piece index per frame, `blank` is the blank's
    /// index, `seconds` the audio's length, which the frames share evenly.
    static func words(best: [Int], blank: Int, vocab: [String], seconds: Double) -> [Word] {
        let frames = best.count
        let frameSec = frames > 0 ? seconds / Double(frames) : 0.04
        var out: [Word] = []
        var cur = "", start: Double?, prev = -1
        for (t, v) in best.enumerated() {
            if v != prev && v != blank && v < vocab.count {
                let piece = vocab[v]
                if piece.hasPrefix("\u{2581}") {
                    if !cur.isEmpty { out.append(Word(text: cur, start: start ?? 0, end: Double(t) * frameSec)) }
                    cur = String(piece.dropFirst())
                    start = Double(t) * frameSec
                } else {
                    if start == nil { start = Double(t) * frameSec }
                    cur += piece
                }
            }
            prev = v
        }
        if !cur.isEmpty { out.append(Word(text: cur, start: start ?? 0, end: Double(frames) * frameSec)) }
        return out
    }
}
