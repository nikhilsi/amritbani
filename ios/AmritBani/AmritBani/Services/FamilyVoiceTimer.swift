import AVFoundation
import Foundation

/// Family voices (#667, docs/family-voice-spec.md F1): works out when each line of a bani starts in a family
/// member's recording, on the phone. The kirtan model hears the recording in 30-second windows that overlap by
/// 5 seconds, as the trial did (scripts/trials/2026-12-01-kirtan/paath_timing.py, part 5), and PaathTiming
/// places the lines and words the way the pipeline did. Plain data in and out, off the main thread.
nonisolated enum FamilyVoiceTimer {
    /// One row of the bani (all lengths), as the reader numbers them.
    struct Line: Sendable {
        let id: Int
        let row: Int
        let roman: String
        /// The line's spoken Gurmukhi words, counted as the reader counts them: word times are kept only when
        /// they match (ReaderLogic.spokenWordIndices).
        let spokenGurmukhi: Int
    }

    struct Result: Sendable {
        /// Timing rows in the bundled files' form: [line ID, start, end, flag, row, word 2 start, ...].
        let rows: [[Double]]
        let duration: Double
    }

    static let window = 30.0
    static let hop = 25.0

    /// Times `audio` against `lines`. `progress` gets the share done, 0 to 1. Stops with CancellationError when
    /// its task is cancelled (the sheet closed).
    static func time(_ audio: URL, lines: [Line], model: KirtanModel, progress: @Sendable (Double) -> Void) throws -> Result {
        let (words, duration) = try hear(audio, model: model) { progress(0.9 * $0) }
        let heard = words.enumerated()
            .compactMap { i, w -> (Int, PaathTiming.Heard)? in
                let key = Array(SoundKey.key(w.text).utf8)
                return key.isEmpty ? nil : (i, PaathTiming.Heard(key: key, start: w.start, end: w.end))
            }
            .sorted { $0.1.start != $1.1.start ? $0.1.start < $1.1.start : $0.0 < $1.0 }   // stable, as Python's sort
            .map(\.1)
        try Task.checkCancellation()
        let entries = PaathTiming.familyRows(lines.map(\.roman), heard, duration: duration)
        try Task.checkCancellation()
        var rows: [[Double]] = []
        for e in entries {
            let line = lines[e.line]
            var row = [Double(line.id), e.start, e.end, Double(e.flag), Double(line.row)]
            // Word starts on a lit line whose spoken words the reader counts the same, from the row's own
            // times, as word_timings.py works from the timing file.
            if e.flag == 0 {
                let spoken = PaathTiming.spokenRoman(line.roman)
                if spoken.count >= 2, spoken.count == line.spokenGurmukhi,
                   let starts = PaathTiming.wordStarts(spoken, e.start, e.end, heard) {
                    row += starts.dropFirst().map(PaathTiming.round2)
                }
            }
            rows.append(row)
        }
        progress(1)
        return Result(rows: rows, duration: duration)
    }

    /// Times a recording of one shabad (#804): its lines in the order sung, repeats included. Rows as above, with
    /// the line's place in the shabad for the row.
    static func timeShabad(_ audio: URL, lines: [(id: Int, gurmukhi: String)], model: KirtanModel,
                           progress: @Sendable (Double) -> Void) throws -> Result {
        let index = model.pieceIndex
        let tracker = KirtanTiming.Tracker(lines.map { l in KirtanTiming.spoken(l.gurmukhi).map { KirtanTiming.pieces($0, index) } },
                                           blank: model.blank)
        // Windows of 30 seconds that overlap by 5. Each frame comes from the window it sits deeper in, and a middle
        // window gives exactly 25 seconds of them, so the times never drift (the trial's review).
        let edge = Int((window - hop) / 2 / KirtanTiming.frame), step = Int((hop / KirtanTiming.frame).rounded())
        let duration = try eachWindow(audio) { samples, start, duration in
            if start == 0 { tracker.expect(frames: Int(duration / KirtanTiming.frame) + 50) }
            let last = start + window >= duration
            let from = start == 0 ? 0 : edge
            _ = try model.eachFrame(samples) { t, scores in
                if t >= from, last || t < edge + step { tracker.feed(scores) }
            }
            progress(min(1, (start + hop) / max(duration, 1)))
            return !last
        }
        try Task.checkCancellation()
        let rows = KirtanTiming.rows(tracker, duration: duration).map { r in
            [Double(lines[Int(r[0])].id), r[1], r[2], r[3], r[0]] + r[4...]
        }
        return Result(rows: rows, duration: duration)
    }

    /// The recording's words with their times: 16 kHz mono, a 30-second window every 25 seconds. A word in an
    /// overlap is kept from the window where it sits further from the edge.
    static func hear(_ audio: URL, model: KirtanModel, progress: @Sendable (Double) -> Void) throws -> ([KirtanDecoder.Word], Double) {
        var words: [KirtanDecoder.Word] = []
        let duration = try eachWindow(audio) { samples, start, duration in
            let got = try model.words(samples)
            let lo = start == 0 ? 0 : (window - hop) / 2
            // The last window keeps to its end: it's the last when no window starts after it (review finding
            // 10; the trial's `start + window` kept some words twice when the length ran 2.5 to 5 s past a hop).
            let hi = start + hop < duration ? window - (window - hop) / 2 : window
            for w in got where lo <= w.start && w.start < hi {
                words.append(KirtanDecoder.Word(text: w.text, start: start + w.start, end: start + w.end))
            }
            progress(min(1, (start + hop) / max(duration, 1)))
            return true
        }
        return (words, duration)
    }

    /// Reads a recording as 16 kHz mono and hands over a 30-second window every 25 seconds, with where it starts and
    /// the recording's length, until the recording ends or `body` says it needs no more. Returns the length.
    private static func eachWindow(_ audio: URL, _ body: (_ samples: [Float], _ start: Double, _ duration: Double) throws -> Bool) throws -> Double {
        let file = try AVAudioFile(forReading: audio)
        let inFormat = file.processingFormat
        let duration = Double(file.length) / inFormat.sampleRate
        let rate = Double(KirtanModel.sampleRate)
        guard let outFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: inFormat, to: outFormat) else { throw CocoaError(.fileReadCorruptFile) }
        converter.downmix = true                              // stereo heard as both channels, not the left
        let windowSamples = Int(window * rate), hopSamples = Int(hop * rate)
        let chunk: AVAudioFrameCount = 1 << 16
        var buffer: [Float] = []
        buffer.reserveCapacity(windowSamples + Int(chunk))
        var start = 0.0
        var wanted = true

        func look() throws {
            guard !buffer.isEmpty else {                      // the file ran a little short of its length
                start = duration
                return
            }
            try Task.checkCancellation()
            wanted = try body(Array(buffer.prefix(windowSamples)), start, duration)
            buffer.removeFirst(min(hopSamples, buffer.count))
            start += hop
        }

        var ended = false
        while !ended, wanted {
            guard let input = AVAudioPCMBuffer(pcmFormat: inFormat, frameCapacity: chunk) else { throw CocoaError(.fileReadCorruptFile) }
            // Reading past the end throws (end of file, -39) rather than returning nothing, so stop at the length.
            let left = file.length - file.framePosition
            if left > 0 { try file.read(into: input, frameCount: AVAudioFrameCount(min(Int64(chunk), left))) }
            if input.frameLength == 0 { ended = true }
            let capacity = AVAudioFrameCount(Double(input.frameLength) * rate / inFormat.sampleRate) + 4096
            guard let output = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: capacity) else { throw CocoaError(.fileReadCorruptFile) }
            var given = false
            var error: NSError?
            let status = converter.convert(to: output, error: &error) { _, inputStatus in
                if ended {
                    inputStatus.pointee = .endOfStream
                    return nil
                }
                if given {
                    inputStatus.pointee = .noDataNow
                    return nil
                }
                given = true
                inputStatus.pointee = .haveData
                return input
            }
            if let error { throw error }
            if status == .error { throw CocoaError(.fileReadCorruptFile) }
            if let data = output.floatChannelData?[0] {
                buffer.append(contentsOf: UnsafeBufferPointer(start: data, count: Int(output.frameLength)))
            }
            while wanted, buffer.count >= windowSamples { try look() }
        }
        while wanted, start < duration { try look() }         // the last, shorter windows
        return duration
    }
}
