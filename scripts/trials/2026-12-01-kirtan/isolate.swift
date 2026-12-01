// Trial tool (#674): run a recording through Apple's sound isolation audio unit (AUSoundIsolation, the
// "voice" model iOS has had since 16, high quality since 18), offline, and write what's left: the singing
// with the harmonium and tabla turned down. Mac only; the phone would use the same unit live.
// Usage: isolate <in.wav> <out.wav>
import AVFoundation
import AudioToolbox

@main
struct Isolate {
    static func main() throws {
        let args = CommandLine.arguments
        guard args.count == 3 else { print("usage: isolate in.wav out.wav"); exit(2) }
        let input = try AVAudioFile(forReading: URL(fileURLWithPath: args[1]))
        let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        let desc = AudioComponentDescription(componentType: kAudioUnitType_Effect,
                                             componentSubType: kAudioUnitSubType_AUSoundIsolation,
                                             componentManufacturer: kAudioUnitManufacturer_Apple,
                                             componentFlags: 0, componentFlagsMask: 0)
        let isolation = AVAudioUnitEffect(audioComponentDescription: desc)
        let convert = AVAudioMixerNode()      // takes the file's rate to the 48 kHz the unit works at
        engine.attach(player)
        engine.attach(convert)
        engine.attach(isolation)
        engine.connect(player, to: convert, format: input.processingFormat)
        engine.connect(convert, to: isolation, format: format)
        engine.connect(isolation, to: engine.mainMixerNode, format: format)
        let au = isolation.audioUnit
        let wet: AudioUnitParameterValue = 100
        AudioUnitSetParameter(au, kAUSoundIsolationParam_WetDryMixPercent, kAudioUnitScope_Global, 0, wet, 0)
        var kind = AudioUnitParameterValue(kAUSoundIsolationSoundType_HighQualityVoice)
        if AudioUnitSetParameter(au, kAUSoundIsolationParam_SoundToIsolate, kAudioUnitScope_Global, 0, kind, 0) != noErr {
            kind = AudioUnitParameterValue(kAUSoundIsolationSoundType_Voice)
            AudioUnitSetParameter(au, kAUSoundIsolationParam_SoundToIsolate, kAudioUnitScope_Global, 0, kind, 0)
        }
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
        try engine.start()
        player.scheduleFile(input, at: nil)
        player.play()
        let out = try AVAudioFile(forWriting: URL(fileURLWithPath: args[2]), settings: format.settings)
        let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: engine.manualRenderingMaximumFrameCount)!
        let total = AVAudioFramePosition(Double(input.length) * 48000 / input.processingFormat.sampleRate)
        while engine.manualRenderingSampleTime < total {
            let frames = min(AVAudioFrameCount(total - engine.manualRenderingSampleTime), buffer.frameCapacity)
            let status = try engine.renderOffline(frames, to: buffer)
            if status == .success { try out.write(from: buffer) } else if status == .error { print("render error"); exit(1) }
        }
        engine.stop()
    }
}
