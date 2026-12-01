import AVFoundation
import CoreML
import XCTest
@testable import AmritBaniCore

/// Listen (#689): the app's Core ML runner (KirtanModel) must hear the same words as the same 8-bit model run
/// from Python (fixture from bench.coreml_transcriber). That checks the input layout, the reading of the
/// output and the decoding together. Skips when the model or the trial clips aren't on this Mac (they live in
/// data/raw, not in git).
final class KirtanModelTests: XCTestCase {

    private struct Fixture: Decodable {
        struct Case: Decodable { let clip: String; let words: [String] }
        let cases: [Case]
    }

    private func root() -> URL {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return url
    }

    private func samples(_ url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        XCTAssertEqual(format.sampleRate, 16_000)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length))!
        try file.read(into: buffer)
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    }

    func testTheAppHearsWhatThePythonHeard() async throws {
        let dir = root().appendingPathComponent("data/raw/tools/kirtan-model")
        let package = dir.appendingPathComponent("kirtan-int8-fp32.mlpackage")      // the one the app downloads
        let clips = root().appendingPathComponent("data/raw/kirtan-trial/clips")
        guard FileManager.default.fileExists(atPath: package.path), FileManager.default.fileExists(atPath: clips.path) else {
            throw XCTSkip("The Core ML model or the trial clips aren't on this Mac.")
        }
        let compiled = try await MLModel.compileModel(at: package)
        let model = try KirtanModel(compiledModel: compiled, vocabulary: dir.appendingPathComponent("edge-vocab.json"))
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf:
            root().appendingPathComponent("ios/AmritBaniTests/Fixtures/kirtan-model-words.json")))
        for c in fixture.cases {
            let words = try model.words(samples(clips.appendingPathComponent(c.clip + ".wav"))).map(\.text)
            let same = zip(words, c.words).filter { $0 == $1 }.count
            print("[kirtan] \(c.clip): \(same) of \(c.words.count) words the same")
            XCTAssertGreaterThanOrEqual(Double(same), 0.9 * Double(c.words.count), "\(c.clip): \(words) vs \(c.words)")
        }
    }
}
