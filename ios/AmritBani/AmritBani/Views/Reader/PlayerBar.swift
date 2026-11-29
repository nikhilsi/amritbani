import SwiftUI

/// The player at the bottom of a bani (spec 3.3, 3.5): play and pause, 15 seconds back and forward,
/// the position, the speed, the voice, and the Follow switch that keeps the lit line in view.
struct PlayerBar: View {
    @Bindable var playback: PlaybackService
    let theme: AppTheme
    /// This bani's recording is the one loaded in the player.
    let isLoaded: Bool
    let voice: String
    /// The saved line's Roman letters, shown before playback starts when there's a place to continue from.
    let continueLine: String?
    let onPlay: () -> Void
    let onStartOver: () -> Void
    @Binding var follow: Bool

    @State private var scrubbing: Double?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 8) {
            if isLoaded, let problem = playback.problem {
                Text(problem)
                    .font(.footnote)
                    .foregroundStyle(theme.primaryTextColor)
                    .multilineTextAlignment(.center)
            }
            if isLoaded {
                position
            } else if let continueLine {
                HStack(spacing: 12) {
                    Text("Continue from: \(continueLine)")
                        .lineLimit(1)
                        .foregroundStyle(theme.secondaryTextColor)
                    Spacer(minLength: 4)
                    Button("Start over", action: onStartOver)
                        .foregroundStyle(theme.accentColor)
                }
                .font(.footnote)
            }
            HStack {
                speedMenu
                Spacer(minLength: 8)
                Button { playback.skip(-15) } label: {
                    Image(systemName: "gobackward.15").font(.title2)
                }
                .disabled(!isLoaded)
                .accessibilityLabel("Back 15 seconds")
                Button {
                    isLoaded ? playback.toggle() : onPlay()
                } label: {
                    ZStack {
                        Image(systemName: isLoaded && playback.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 48))
                        if isLoaded && playback.isWaiting {
                            ProgressView().tint(.white)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .accessibilityLabel(isLoaded && playback.isPlaying ? "Pause" : "Play")
                Button { playback.skip(15) } label: {
                    Image(systemName: "goforward.15").font(.title2)
                }
                .disabled(!isLoaded)
                .accessibilityLabel("Forward 15 seconds")
                Spacer(minLength: 8)
                Button { follow.toggle() } label: {
                    if typeSize.isAccessibilitySize {
                        Image(systemName: follow ? "checkmark.circle.fill" : "circle")
                    } else {
                        Label("Follow", systemImage: follow ? "checkmark.circle.fill" : "circle")
                            .font(.caption)
                    }
                }
                .accessibilityLabel("Follow along")
                .accessibilityValue(follow ? "On" : "Off")
            }
            .foregroundStyle(theme.accentColor)
            Text(voice)
                .font(.caption)
                .foregroundStyle(theme.secondaryTextColor)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity)
        .background(theme.cardBackgroundColor.ignoresSafeArea(edges: .bottom))
    }

    private var position: some View {
        let shown = scrubbing ?? playback.time
        return VStack(spacing: 2) {
            Slider(value: Binding(get: { shown }, set: { scrubbing = $0 }),
                   in: 0...max(1, playback.duration),
                   onEditingChanged: { editing in
                       if !editing, let target = scrubbing {
                           playback.seek(to: target)
                           scrubbing = nil
                       }
                   })
                .tint(theme.accentColor)
                .accessibilityLabel("Position")
                .accessibilityValue(clock(shown))
                .accessibilityAdjustableAction { direction in
                    // VoiceOver's swipe up and down: the slider's own drag path never reaches seek.
                    switch direction {
                    case .increment: playback.skip(15)
                    case .decrement: playback.skip(-15)
                    @unknown default: break
                    }
                }
            HStack {
                Text(clock(shown))
                Spacer()
                Text("-" + clock(max(0, playback.duration - shown)))
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(theme.secondaryTextColor)
        }
    }

    private var speedMenu: some View {
        Menu {
            Picker("Speed", selection: $playback.speed) {
                ForEach(PlaybackLogic.speeds, id: \.self) { Text(speedLabel($0)).tag($0) }
            }
        } label: {
            Text(speedLabel(playback.speed))
                .font(.subheadline.weight(.semibold).monospacedDigit())
        }
        .accessibilityLabel("Speed")
        .accessibilityValue(speedLabel(playback.speed))
    }

    private func speedLabel(_ speed: Float) -> String {
        String(format: "%g", speed) + "x"    // 0.25x, 0.5x, 1x, 2x
    }

    private func clock(_ seconds: Double) -> String {
        let s = Int(seconds.rounded(.down))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}
