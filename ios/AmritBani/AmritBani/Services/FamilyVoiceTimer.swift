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

    /// Times `audio` against `lines`. `progress` gets the share heard so far, 0 to 1.
    static func time(_ audio: URL, lines: [Line], model: KirtanModel, progress: @Sendable (Double) -> Void) throws -> Result {
        let (words, duration) = try hear(audio, model: model, progress: progress)
        let heard = words.enumerated()
            .compactMap { i, w -> (Int, PaathTiming.Heard)? in
                let key = Array(SoundKey.key(w.text).utf8)
                return key.isEmpty ? nil : (i, PaathTiming.Heard(key: key, start: w.start, end: w.end))
            }
            .sorted { $0.1.start != $1.1.start ? $0.1.start < $1.1.start : $0.0 < $1.0 }   // stable, as Python's sort
            .map(\.1)
        let romans = lines.map(\.roman)
        let places = duration <= PaathTiming.exactMax ? PaathTiming.lineStarts(romans, heard)
                                                      : PaathTiming.longLineStarts(romans, heard)
        let joined = romans.map { PaathTiming.lineKeys($0).flatMap { $0 } }
        var rows: [[Double]] = []
        for (k, line) in lines.enumerated() {
            guard let start = places[k].start, let end = places[k].end else { continue }
            let passed = PaathTiming.passes(joined, k, places[k], heard)
            var row = [Double(line.id), round2(start), round2(end), passed ? 0 : 1, Double(line.row)]
            if passed {
                let spoken = PaathTiming.spokenRoman(line.roman)
                if spoken.count >= 2, spoken.count == line.spokenGurmukhi,
                   let starts = PaathTiming.wordStarts(spoken, start, end, heard) {
                    row += starts.dropFirst().map(round2)
                }
            }
            rows.append(row)
        }
        // The player finds the line by time, so the rows go in time order.
        rows = rows.enumerated().sorted { $0.1[1] != $1.1[1] ? $0.1[1] < $1.1[1] : $0.0 < $1.0 }.map(\.1)
        return Result(rows: rows, duration: duration)
    }

    private static func round2(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// The recording's words with their times: 16 kHz mono, a 30-second window every 25 seconds. A word in an
    /// overlap is kept from the window where it sits further from the edge.
    static func hear(_ audio: URL, model: KirtanModel, progress: @Sendable (Double) -> Void) throws -> ([KirtanDecoder.Word], Double) {
        let file = try AVAudioFile(forReading: audio)
        let inFormat = file.processingFormat
        let duration = Double(file.length) / inFormat.sampleRate
        let rate = Double(KirtanModel.sampleRate)
        guard let outFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: inFormat, to: outFormat) else { throw CocoaError(.fileReadCorruptFile) }
        let windowSamples = Int(window * rate), hopSamples = Int(hop * rate)
        let chunk: AVAudioFrameCount = 1 << 16
        var buffer: [Float] = []
        buffer.reserveCapacity(windowSamples + Int(chunk))
        var start = 0.0
        var words: [KirtanDecoder.Word] = []

        func look() throws {
            guard !buffer.isEmpty else {                      // the file ran a little short of its length
                start = duration
                return
            }
            let got = try model.words(Array(buffer.prefix(windowSamples)))
            let lo = start == 0 ? 0 : (window - hop) / 2
            let hi = start + window < duration ? window - (window - hop) / 2 : window
            for w in got where lo <= w.start && w.start < hi {
                words.append(KirtanDecoder.Word(text: w.text, start: start + w.start, end: start + w.end))
            }
            buffer.removeFirst(min(hopSamples, buffer.count))
            start += hop
            progress(min(1, start / max(duration, 1)))
        }

        var ended = false
        while !ended {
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
            while buffer.count >= windowSamples { try look() }
        }
        while start < duration { try look() }                 // the last, shorter windows
        return (words, duration)
    }
}
