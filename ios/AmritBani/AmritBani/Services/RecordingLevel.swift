import Foundation

/// How loud a recording that carries on from Find by listening is (#804). That microphone is on in iOS's measurement
/// mode, which adds no volume: on an iPhone 18 Pro Max the recording came out 24 dB softer than one started from a page,
/// where iOS sets the level. This makes it as loud as that one.
///
/// The boost comes from what was heard before Record was tapped and stays the same, so the kirtan keeps its own loud
/// and soft. It's turned down only when something louder would go over the top, and comes back slowly after.
nonisolated struct RecordingLevel {
    /// Where the kirtan's louder moments go: three tenths of a second in four are softer than this. A recording started
    /// from a page has them here.
    static let loud: Float = 0.21
    /// Anything louder than this turns the boost down.
    static let top: Float = 0.9
    /// 32 dB. A room quieter than that stays quiet, rather than all hiss.
    static let most: Float = 40
    /// How fast it comes back after being turned down: 4 dB a second.
    private static let back: Float = 4

    private let boost: Float
    private var now: Float
    /// Samples in a tenth of a second.
    private let step: Int
    /// Samples in 2 milliseconds: how fast it's turned down, so a drum hit isn't cut off.
    private let quick: Int

    init(heard: [Float], rate: Double) {
        let step = max(1, Int(rate / 10))
        self.step = step
        quick = max(1, Int(rate / 500))
        let peaks = stride(from: 0, to: heard.count, by: step).map { Self.peak(heard[$0..<min($0 + step, heard.count)]) }.sorted()
        // Not the very loudest: those can be a knock, or someone talking beside the phone.
        let usual = peaks.isEmpty ? 0 : peaks[peaks.count * 3 / 4]
        boost = usual > 0 ? min(Self.most, max(1, Self.loud / usual)) : 1
        now = boost
    }

    /// The samples at the recording's level.
    mutating func apply(_ samples: [Float]) -> [Float] {
        var out = samples
        for start in stride(from: 0, to: samples.count, by: step) {
            let end = min(start + step, samples.count)
            let peak = Self.peak(samples[start..<end])
            var next = min(boost, now * pow(10, Self.back / 20 * Float(end - start) / Float(step * 10)))
            if peak * next > Self.top { next = Self.top / peak }
            // It moves evenly, so no step is heard: down at once, and back over the whole tenth of a second.
            let over = next < now ? min(quick, end - start) : end - start
            for i in start..<end {
                let gain = i - start < over ? now + (next - now) * Float(i - start) / Float(over) : next
                out[i] = min(1, max(-1, samples[i] * gain))
            }
            now = next
        }
        return out
    }

    private static func peak(_ samples: ArraySlice<Float>) -> Float {
        samples.reduce(0) { max($0, abs($1)) }
    }
}
