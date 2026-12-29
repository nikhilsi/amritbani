import SwiftUI

/// The player at the bottom of a bani (spec 3.3, 3.5, 3.6): play and pause, the previous and next line
/// (and bani, in a set), the position, the speed, the voice with a picker when there's more than one,
/// and the Follow switch that keeps the lit line in view. The lock screen keeps 15-second skips.
struct PlayerBar: View {
    /// The Play button follows the text size, up to 64 pt (breaker finding 8).
    @ScaledMetric(relativeTo: .title2) private var playSize: CGFloat = 48
    @Bindable var playback: PlaybackService
    let theme: AppTheme
    /// This bani's recording is the one loaded in the player.
    let isLoaded: Bool
    let voice: String
    /// The voices that recite this bani at this length, or this book, for the picker.
    let voices: [VoiceChoice]
    let onChooseVoice: (Int) -> Void
    /// Says which voice is playing when the chosen one doesn't recite this length (spec 3.6).
    let fallbackNote: String?
    /// The saved line's Roman letters, shown before playback starts when there's a place to continue from.
    let continueLine: String?
    let onPlay: () -> Void
    /// Called when Play carries on with what's loaded, before it plays.
    var onResume: () -> Void = {}
    let onStartOver: () -> Void
    /// A book's page says "Top of the ang": it plays the page from its top, not the book from the start.
    var startOverLabel = String(localized: "Start over")
    /// False for a recording with no line timings (spec 3.3): Previous and Next skip 15 seconds, and
    /// Follow is hidden.
    var timed = true
    @Binding var follow: Bool
    /// Family voices (#667): the voice menu's Add a family voice, on a bani's player.
    var onAddFamilyVoice: (() -> Void)? = nil
    /// The voice playing, by number, so the menu's check never lands on two voices with one name.
    var voiceId: Int? = nil
    /// Learn (#645): beside the voice, with the bani's progress on its label. Nil where there's no lesson.
    var learnLabel: String? = nil
    var onLearn: (() -> Void)? = nil

    /// The slider's own value: it follows the clock while you're not touching it. A binding rebuilt with
    /// the bar ten times a second during play lost the drag, so letting go never moved the audio (phone
    /// test round 2, the same cause as the voice menu in round 1).
    @State private var sliderValue: Double = 0
    @State private var dragging = false

    var body: some View {
        VStack(spacing: 8) {
            if isLoaded, let problem = playback.problem {
                Text(problem)
                    .font(.footnote)
                    .foregroundStyle(theme.primaryTextColor)
                    .multilineTextAlignment(.center)
            } else if isLoaded, playback.stalled {
                Text("Waiting for the internet.")
                    .font(.footnote)
                    .foregroundStyle(theme.primaryTextColor)
            }
            if isLoaded {
                position
            } else if let continueLine {
                HStack(spacing: 12) {
                    Text("Continue from: \(continueLine)")
                        .lineLimit(3)               // three lines at most: a pointer to the place, which the page
                                                    // shows in full; a long line ends in "..." at AX-XL (#714)
                        .accessibilityIdentifier("player.continue")
                        .foregroundStyle(theme.secondaryTextColor)
                    Spacer(minLength: 4)
                    Button(action: onStartOver) {
                        Text(startOverLabel)
                            .frame(minHeight: 44)   // a full-size tap area (accessibility audit, #714)
                            .contentShape(Rectangle())
                    }
                    .foregroundStyle(theme.accentColor)
                }
                .font(.footnote)
            }
            HStack {
                speedMenu
                Spacer(minLength: 8)
                Button { timed ? playback.previousLine() : playback.skip(-15) } label: {
                    Image(systemName: timed ? "backward.end.fill" : "gobackward.15").font(.title2)
                        .frame(minWidth: 44, minHeight: 44)     // a full-size tap area (#714)
                        .contentShape(Rectangle())
                }
                .disabled(!isLoaded)
                .accessibilityLabel(timed ? "Previous line" : "Back 15 seconds")
                Button {
                    if isLoaded {
                        if !playback.isPlaying { onResume() }
                        playback.toggle()
                    } else {
                        onPlay()
                    }
                } label: {
                    ZStack {
                        Image(systemName: isLoaded && playback.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: min(playSize, 64)))
                        if isLoaded && playback.isWaiting {
                            ProgressView().tint(theme.onAccentColor)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .accessibilityLabel(isLoaded && playback.isPlaying ? "Pause" : "Play")
                .accessibilityIdentifier("player.play")
                Button { timed ? playback.nextLine() : playback.skip(15) } label: {
                    Image(systemName: timed ? "forward.end.fill" : "goforward.15").font(.title2)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .disabled(!isLoaded)
                .accessibilityLabel(timed ? "Next line" : "Forward 15 seconds")
                Spacer(minLength: 8)
                Button { follow.toggle() } label: {
                    // The word where it fits (the iPad at any size), else the icon alone (#714).
                    ViewThatFits(in: .horizontal) {
                        Label("Follow", systemImage: follow ? "checkmark.circle.fill" : "circle")
                            .font(.caption)
                            .fixedSize()
                        Image(systemName: follow ? "checkmark.circle.fill" : "circle")
                    }
                    .frame(minWidth: 44, minHeight: 44)         // a full-size tap area (#714)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Follow along")
                .accessibilityIdentifier("player.follow")
                .accessibilityValue(follow ? "On" : "Off")
                .opacity(timed ? 1 : 0)                 // keeps the bar's layout when hidden
                .disabled(!timed)
                .accessibilityHidden(!timed)
            }
            .foregroundStyle(theme.accentColor)
            voiceLine
            if let fallbackNote {
                Text(fallbackNote)
                    .font(.caption2)
                    .foregroundStyle(theme.secondaryTextColor)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity)
        // The player stops growing at the first accessibility text size, so the page keeps room to read;
        // the Gurbani above it grows all the way (#714).
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .contain)   // the bar as a group, its buttons inside keep their names
        .accessibilityIdentifier("player.bar")
        .background(theme.cardBackgroundColor.ignoresSafeArea(edges: .bottom))
    }

    /// The voice, with a menu to change it when the bani has more than one at this length, and the set's
    /// name and place when a set is playing.
    @ViewBuilder
    private var voiceLine: some View {
        VStack(spacing: 4) {
            if isLoaded, let set = playback.setName {
                // A set counts its banis; a whole book just names itself (its recordings aren't units a
                // listener knows).
                Text(playback.isBook ? set : String(localized: "\(set) · \(playback.index + 1) of \(playback.items.count)"))
                    .font(.caption)
                    .foregroundStyle(theme.secondaryTextColor)
                    .lineLimit(1)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { voiceButton; learnButton }
                VStack(spacing: 4) { voiceButton; learnButton }
            }
        }
    }

    private var voiceButton: some View {
        VoiceButton(voice: voice, voiceId: voiceId, voices: voices, onChoose: onChooseVoice, onAdd: onAddFamilyVoice, theme: theme)
            .equatable()
    }

    /// Learn (#645), beside the voice, with the bani's progress on its label.
    @ViewBuilder
    private var learnButton: some View {
        if let onLearn, let learnLabel {
            Button { onLearn() } label: {
                Label(learnLabel, systemImage: "graduationcap")
                    .lineLimit(2)                   // wraps at large text sizes, not cut off (#714)
                    .multilineTextAlignment(.center)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(theme.accentColor)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Capsule().strokeBorder(theme.accentColor.opacity(0.5), lineWidth: 1))
                    .contentShape(Capsule())
                    .padding(.vertical, 4)
            }
        }
    }

    private var position: some View {
        let shown = dragging ? sliderValue : playback.time
        return VStack(spacing: 2) {
            Slider(value: $sliderValue,
                   in: 0...max(1, playback.duration),
                   onEditingChanged: { editing in
                       dragging = editing
                       if !editing { playback.seek(to: sliderValue) }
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
        .onAppear { sliderValue = playback.time }
        .onChange(of: playback.time) { _, t in if !dragging { sliderValue = t } }
    }

    private var speedMenu: some View {
        Menu {
            Picker("Speed", selection: $playback.speed) {
                ForEach(PlaybackLogic.speeds, id: \.self) { Text(speedLabel($0)).tag($0) }
            }
        } label: {
            Text(speedLabel(playback.speed))
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .fixedSize()                                // "1x" never breaks onto two lines (#714)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)   // a full-size tap area (#714)
                .contentShape(Rectangle())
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

/// The voice, as a button with room to tap (phone test round 1). Its own view, compared by voice and
/// choices only, so it doesn't redraw with the clock while a menu is open: the old picker, rebuilt ten
/// times a second during play, lost the choice (phone test round 1). Plain buttons, no picker binding.
struct VoiceButton: View, Equatable {
    let voice: String
    var voiceId: Int? = nil
    let voices: [VoiceChoice]
    let onChoose: (Int) -> Void
    /// Family voices (#667): a bani's menu ends with Add a family voice. Nil for the whole books.
    var onAdd: (() -> Void)? = nil
    let theme: AppTheme

    static func == (a: VoiceButton, b: VoiceButton) -> Bool {
        a.voice == b.voice && a.voiceId == b.voiceId && a.voices == b.voices && a.theme.name == b.theme.name && (a.onAdd == nil) == (b.onAdd == nil)
    }

    var body: some View {
        if voices.count > 1 || onAdd != nil {
            Menu {
                VoiceChoices(voice: voice, voiceId: voiceId, voices: voices, onChoose: onChoose)
                if let onAdd {
                    Divider()
                    Button { onAdd() } label: { Label("Add a family voice", systemImage: "plus") }
                }
            } label: {
                HStack(spacing: 6) {
                    Text("Voice: \(localizedName(voice))")
                        .lineLimit(2)               // wraps at large text sizes, not cut off (#714)
                        .multilineTextAlignment(.center)
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.semibold))
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(theme.accentColor)
                .padding(.horizontal, 16)
                .frame(minHeight: 36)
                .background(Capsule().strokeBorder(theme.accentColor.opacity(0.5), lineWidth: 1))
                .contentShape(Capsule())
                .padding(.vertical, 4)              // a 44-point tap area with the padding
            }
            .accessibilityLabel("Voice")
            .accessibilityValue(localizedName(voice))
        } else {
            Text(localizedName(voice))
                .font(.caption)
                .foregroundStyle(theme.secondaryTextColor)
                .lineLimit(1)
        }
    }
}

/// The voices as plain buttons with a check on the one playing, in the player's Voice menu and the gear's Options panel.
struct VoiceChoices: View {
    let voice: String
    var voiceId: Int? = nil
    let voices: [VoiceChoice]
    let onChoose: (Int) -> Void

    var body: some View {
        ForEach(voices) { v in
            Button { onChoose(v.id) } label: {
                if voiceId.map({ $0 == v.id }) ?? (v.name == voice) {
                    Label(localizedName(v.name), systemImage: "checkmark")
                } else {
                    Text(localizedName(v.name))
                }
            }
        }
    }
}
