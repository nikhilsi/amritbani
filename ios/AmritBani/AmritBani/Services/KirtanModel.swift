import CoreML
import Foundation

/// The kirtan model on Apple's own engine (#689, Listen; docs/listen-spec.md): the kirtan-trained
/// IndicConformer (karansea/indicconformer-stt-pa-ctc-shabad-preview, MIT), converted to Core ML with 8-bit
/// weights and 32-bit math by scripts/trials/2026-12-01-kirtan/coreml_convert.py --fp32. Its input is a fixed 30-second window of
/// 16 kHz audio; shorter audio is padded with silence and its true length passed in. Its output is a score
/// per letter piece per frame, which KirtanDecoder turns into Gurmukhi words.
/// Immutable after loading; Listen runs one prediction at a time off the main thread, so it isn't tied to the
/// main actor (the app's default).
nonisolated final class KirtanModel: @unchecked Sendable {
    static let sampleRate = 16_000
    static let windowSamples = 30 * 16_000

    private let model: MLModel
    private let vocab: [String]
    /// One prediction at a time, whichever thread asks (Learn's review, finding 2).
    private let lock = NSLock()

    /// Loads the compiled model and its vocabulary (KirtanModelStore puts both on the phone).
    init(compiledModel: URL, vocabulary: URL) throws {
        let config = MLModelConfiguration()
        // The processor only. On a Mac, letting Core ML choose took about 0.9 GB and 4 to 6 s for the first
        // window; the processor alone takes 66 MB and under half a second a window (review finding 3). The
        // phone round measures it on an iPhone.
        config.computeUnits = .cpuOnly
        model = try MLModel(contentsOf: compiledModel, configuration: config)
        vocab = try JSONDecoder().decode([String].self, from: Data(contentsOf: vocabulary))
    }

    /// The Gurmukhi words heard in up to 30 seconds of 16 kHz mono audio (the last 30 seconds if longer).
    func words(_ samples: [Float]) throws -> [KirtanDecoder.Word] {
        guard let (scores, frames, count) = try predict(samples) else { return [] }
        let pieces = scores.shape[2].intValue
        let best = Self.bestPerFrame(scores, frames: frames, pieces: pieces)
        return KirtanDecoder.words(best: best, blank: pieces - 1, vocab: vocab,
                                   seconds: Double(count) / Double(Self.sampleRate))
    }

    /// The blank's place among the pieces: the last one.
    var blank: Int { vocab.count }
    var pieceIndex: KirtanTiming.Pieces { KirtanTiming.index(vocab) }

    /// Every piece's score in every frame of up to 30 seconds of audio, handed over a frame at a time (#804).
    func eachFrame(_ samples: [Float], _ body: (Int, UnsafeBufferPointer<Float>) -> Void) throws -> Int {
        guard let (a, frames, _) = try predict(samples) else { return 0 }
        let pieces = a.shape[2].intValue, s1 = a.strides[1].intValue, s2 = a.strides[2].intValue
        var row = [Float](repeating: 0, count: pieces)
        func go<T: BinaryFloatingPoint>(_ p: UnsafeBufferPointer<T>) {
            for t in 0..<frames {
                for v in 0..<pieces { row[v] = Float(p[t * s1 + v * s2]) }
                row.withUnsafeBufferPointer { body(t, $0) }
            }
        }
        switch a.dataType {
        case .float16: a.withUnsafeBufferPointer(ofType: Float16.self) { go($0) }
        case .double: a.withUnsafeBufferPointer(ofType: Double.self) { go($0) }
        default: a.withUnsafeBufferPointer(ofType: Float.self) { go($0) }
        }
        return frames
    }

    /// The model's output for a clip: its scores, how many frames are the clip's, and the samples it heard.
    private func predict(_ samples: [Float]) throws -> (MLMultiArray, frames: Int, samples: Int)? {
        let total = Self.windowSamples
        let clip = samples.count > total ? Array(samples.suffix(total)) : samples
        let audio = try MLMultiArray(shape: [1, NSNumber(value: total)], dataType: .float32)
        audio.withUnsafeMutableBufferPointer(ofType: Float.self) { buffer, _ in
            buffer.initialize(repeating: 0)
            for i in 0..<clip.count { buffer[i] = clip[i] }
        }
        let length = try MLMultiArray(shape: [1], dataType: .int32)
        length[0] = NSNumber(value: clip.count)
        let input = try MLDictionaryFeatureProvider(dictionary: ["audio": audio, "audio_len": length])
        lock.lock()
        defer { lock.unlock() }
        let output = try model.prediction(from: input)
        guard let scores = output.featureValue(for: "log_probs")?.multiArrayValue,
              let frameCount = output.featureValue(for: "out_len")?.multiArrayValue, scores.shape.count == 3 else {
            return nil
        }
        return (scores, min(frameCount[0].intValue, scores.shape[1].intValue), clip.count)
    }

    /// The best piece in each frame, reading the scores in whatever precision Core ML returned them.
    private static func bestPerFrame(_ a: MLMultiArray, frames: Int, pieces: Int) -> [Int] {
        let s1 = a.strides[1].intValue, s2 = a.strides[2].intValue
        func scan<T: BinaryFloatingPoint>(_ p: UnsafeBufferPointer<T>) -> [Int] {
            (0..<frames).map { t in
                var best = 0
                var bestV = -T.infinity
                for v in 0..<pieces {
                    let x = p[t * s1 + v * s2]
                    if x > bestV { bestV = x; best = v }
                }
                return best
            }
        }
        switch a.dataType {
        case .float16:
            return a.withUnsafeBufferPointer(ofType: Float16.self) { p in scan(p) }
        case .double:
            return a.withUnsafeBufferPointer(ofType: Double.self) { p in scan(p) }
        default:
            return a.withUnsafeBufferPointer(ofType: Float.self) { p in scan(p) }
        }
    }
}
