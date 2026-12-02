import AVFoundation
import Foundation

/// A stretch of a recording as 16 kHz mono samples, for the kirtan model (Learn reads the voice's own line with it).
nonisolated enum AudioClip {
    /// The recording between two times, as 16 kHz mono, for the model.
    static func samples(_ file: URL, from start: Double, to end: Double) throws -> [Float] {
        let audio = try AVAudioFile(forReading: file)
        let format = audio.processingFormat
        audio.framePosition = AVAudioFramePosition(max(0, start) * format.sampleRate)
        let frames = AVAudioFrameCount(min(Double(audio.length - audio.framePosition), max(0, end - start) * format.sampleRate))
        guard frames > 0, let input = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let outFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(KirtanModel.sampleRate), channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: format, to: outFormat) else { return [] }
        converter.downmix = true
        try audio.read(into: input, frameCount: frames)
        let capacity = AVAudioFrameCount(Double(input.frameLength) * outFormat.sampleRate / format.sampleRate) + 4096
        guard let output = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: capacity) else { return [] }
        var given = false
        var error: NSError?
        _ = converter.convert(to: output, error: &error) { _, status in
            if given {
                status.pointee = .endOfStream
                return nil
            }
            given = true
            status.pointee = .haveData
            return input
        }
        if let error { throw error }
        guard let data = output.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: data, count: Int(output.frameLength)))
    }
}
