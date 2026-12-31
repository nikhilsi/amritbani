import AudioToolbox
import Foundation

/// A recording being made is written as a plain run of AAC packets (.aac). An .m4a can't be opened until it's closed, so
/// a recording cut off by iOS closing the app (a long call in the middle) would be lost whole; this one can be read up
/// to where it stopped. When it's finished, its packets go into an .m4a as they are: nothing is encoded again, and an
/// hour takes well under a second (#804, its review).
nonisolated enum RecordingFile {
    /// The .m4a beside an .aac, made from it.
    static func m4a(from source: URL) throws -> URL {
        let target = source.deletingPathExtension().appendingPathExtension("m4a")
        var input: AudioFileID?, output: AudioFileID?
        try check(AudioFileOpenURL(source as CFURL, .readPermission, kAudioFileAAC_ADTSType, &input))
        guard let input else { throw CocoaError(.fileReadCorruptFile) }
        defer { AudioFileClose(input) }
        var format = AudioStreamBasicDescription(), size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        try check(AudioFileGetProperty(input, kAudioFilePropertyDataFormat, &size, &format))
        try check(AudioFileCreateWithURL(target as CFURL, kAudioFileM4AType, &format, .eraseFile, &output))
        guard let output else { throw CocoaError(.fileWriteUnknown) }
        do {
            if AudioFileGetPropertyInfo(input, kAudioFilePropertyMagicCookieData, &size, nil) == noErr, size > 0 {
                var cookie = [UInt8](repeating: 0, count: Int(size))
                try check(AudioFileGetProperty(input, kAudioFilePropertyMagicCookieData, &size, &cookie))
                try check(AudioFileSetProperty(output, kAudioFilePropertyMagicCookieData, size, cookie))
            }
            var at: Int64 = 0
            var data = [UInt8](repeating: 0, count: 1 << 18)
            var packets = [AudioStreamPacketDescription](repeating: AudioStreamPacketDescription(), count: 256)
            while true {
                var bytes = UInt32(data.count), count = UInt32(packets.count)
                let status = AudioFileReadPacketData(input, false, &bytes, &packets, at, &count, &data)
                if status != kAudioFileEndOfFileError { try check(status) }
                if count == 0 { break }
                try check(AudioFileWritePackets(output, false, bytes, packets, at, &count, data))
                at += Int64(count)
            }
            guard at > 0 else { throw CocoaError(.fileReadCorruptFile) }
            try check(AudioFileClose(output))
            return target
        } catch {
            AudioFileClose(output)
            try? FileManager.default.removeItem(at: target)
            throw error
        }
    }

    private static func check(_ status: OSStatus) throws {
        if status != noErr { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
}
