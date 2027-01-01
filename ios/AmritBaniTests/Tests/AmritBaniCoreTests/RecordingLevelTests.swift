import XCTest
@testable import AmritBaniCore

/// The loudness of a recording that carries on from Find by listening (#804).
final class RecordingLevelTests: XCTestCase {
    private let rate = 48_000.0

    private func tone(_ peak: Float, seconds: Double) -> [Float] {
        (0..<Int(seconds * rate)).map { peak * sin(Float($0) * 2 * .pi * 300 / Float(rate)) }
    }

    private func peak(_ samples: some Sequence<Float>) -> Float { samples.reduce(0) { max($0, abs($1)) } }

    /// The iPhone's own numbers: a microphone 24 dB softer than a page's recording.
    func testAQuietRoomIsBroughtUp() {
        let heard = tone(0.0132, seconds: 13)
        var level = RecordingLevel(heard: heard, rate: rate)
        XCTAssertEqual(peak(level.apply(heard)), 0.21, accuracy: 0.005)
        XCTAssertEqual(peak(level.apply(tone(0.0066, seconds: 5))), 0.105, accuracy: 0.005, "soft singing stays softer")
    }

    func testALoudRoomIsLeftAlone() {
        let heard = tone(0.6, seconds: 5)
        var level = RecordingLevel(heard: heard, rate: rate)
        XCTAssertEqual(level.apply(heard), heard)
    }

    /// 40 times at most: a silent room isn't made all hiss.
    func testAVeryQuietRoomStaysQuiet() {
        let heard = tone(0.0005, seconds: 5)
        var level = RecordingLevel(heard: heard, rate: rate)
        XCTAssertEqual(peak(level.apply(heard)), 0.02, accuracy: 0.0005)
    }

    /// Someone talks beside the phone, or it's knocked, before Record is tapped: the kirtan's own level still sets it.
    /// So do quiet seconds, even more of them than of kirtan.
    func testWhatIsHeardBesideTheKirtanDoesNotSetTheLevel() {
        let kirtan = tone(0.0132, seconds: 10)
        for other in [tone(0.13, seconds: 2.5), tone(0.0005, seconds: 15)] {
            var level = RecordingLevel(heard: kirtan + other, rate: rate)
            XCTAssertEqual(peak(level.apply(kirtan)), 0.21, accuracy: 0.005)
        }
    }

    /// Ten times louder after the tap: turned down within 2 milliseconds, and only those can be cut off at the top.
    func testSingingThatGetsLouderIsNotCutOff() {
        var level = RecordingLevel(heard: tone(0.0132, seconds: 13), rate: rate)
        let out = level.apply(tone(0.0132, seconds: 1) + tone(0.132, seconds: 5))
        XCTAssertLessThan(out.filter { abs($0) >= 1 }.count, Int(rate / 500))
        XCTAssertEqual(peak(out.suffix(Int(rate))), 0.9, accuracy: 0.02)
    }

    /// The phone is knocked: the kirtan is softer for a moment, and comes back evenly in the seconds after.
    func testItComesBackAfterAKnock() {
        var level = RecordingLevel(heard: tone(0.0132, seconds: 13), rate: rate)
        _ = level.apply(tone(0.264, seconds: 0.1))                  // 20 times louder: turned down by 13.4 dB
        let out = level.apply(tone(0.0132, seconds: 6))
        XCTAssertEqual(peak(out[Int(rate)..<Int(rate * 1.1)]), 0.073, accuracy: 0.005, "4 dB back after a second")
        XCTAssertEqual(peak(out.suffix(Int(rate))), 0.21, accuracy: 0.005, "and all of it in four")
    }

    /// The microphone hands over its sound in small pieces. No step is heard between them, also as the boost comes back.
    func testSmallPiecesMakeNoSteps() {
        let sound = tone(0.0132, seconds: 5)
        var level = RecordingLevel(heard: sound, rate: rate), out: [Float] = []
        _ = level.apply(tone(0.264, seconds: 0.1))
        for start in stride(from: 0, to: sound.count, by: 4096) { out += level.apply(Array(sound[start..<min(start + 4096, sound.count)])) }
        XCTAssertEqual(out.count, sound.count)
        // The gain itself, where the sound isn't near zero: never more than a hair's change from one sample to the next.
        let gains = zip(out, sound).filter { abs($1) > 0.005 }.map { $0 / $1 }
        XCTAssertLessThan(zip(gains, gains.dropFirst()).reduce(Float(0)) { max($0, abs($1.1 - $1.0)) }, 0.05)
    }

    func testSilenceStaysSilent() {
        var level = RecordingLevel(heard: [], rate: rate)
        XCTAssertEqual(level.apply([0, 0, 0]), [0, 0, 0])
        level = RecordingLevel(heard: [Float](repeating: 0, count: 48_000), rate: rate)
        XCTAssertEqual(peak(level.apply([Float](repeating: 0, count: 9_600))), 0)
    }
}
