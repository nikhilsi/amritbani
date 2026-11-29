import SwiftUI

/// One line of Gurbani as the reader draws it (spec 3.2): the Gurmukhi first, in Sant Lipi, then the
/// letters and translation chosen in Settings. Headings are centered.
struct GurbaniLineView: View {
    let item: ReaderItem
    let library: LibraryData
    let settings: AppSettings
    let theme: AppTheme
    /// The line being recited: the theme's highlight with a bar in the margin, so it doesn't rely on
    /// color alone (spec 3.2).
    var lit = false
    /// The line playing when its timing didn't pass the check (spec 3.3): no highlight, only a muted bar
    /// in the margin, so the place stays in view without claiming more than the timing knows.
    var marked = false

    private var size: CGFloat { CGFloat(settings.scaledFontSize) }
    private var line: Line { item.line }
    private var alignment: HorizontalAlignment { item.heading ? .center : .leading }
    private var textAlignment: TextAlignment { item.heading ? .center : .leading }

    var body: some View {
        VStack(alignment: alignment, spacing: size * 0.22) {
            Text(gurmukhi)
                .font(GurmukhiFont.font(size: item.heading ? size * 0.9 : size, weight: item.heading ? 500 : GurmukhiFont.regular))
                .foregroundStyle(theme.primaryTextColor)
                .lineSpacing(size * 0.15)
            if settings.showRoman, !line.r.isEmpty {
                Text(line.r)
                    .font(.system(size: size * 0.7))
                    .foregroundStyle(theme.secondaryTextColor)
            }
            if settings.showHindi, !line.h.isEmpty {
                Text(line.h)
                    .font(.system(size: size * 0.72))
                    .foregroundStyle(theme.secondaryTextColor)
            }
            if let translation {
                Text(ReaderLogic.displayGurmukhi(translation))     // Punjabi translations carry the same marks
                    .font(.system(size: size * 0.74))
                    .foregroundStyle(theme.primaryTextColor)
                    .lineSpacing(2)
            }
            if settings.showWordMeanings, let meanings = line.pm, !meanings.isEmpty {
                Text(ReaderLogic.displayGurmukhi(meanings))
                    .font(GurmukhiFont.font(size: size * 0.66))
                    .foregroundStyle(theme.secondaryTextColor)
            }
        }
        .multilineTextAlignment(textAlignment)
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(lit ? theme.highlightColor : Color.clear))
        .overlay(alignment: .leading) {
            if lit || marked {
                RoundedRectangle(cornerRadius: 2)
                    .fill(lit ? theme.highlightBarColor : theme.secondaryTextColor)
                    .frame(width: lit ? 4 : 2)
                    .padding(.vertical, 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([line.r, translation ?? ""].filter { !$0.isEmpty }.joined(separator: ". "))
        .accessibilityAddTraits(item.heading ? .isHeader : [])
        .accessibilityAddTraits(lit || marked ? .isSelected : [])
    }

    /// The Gurmukhi with pause marks: the word before a main pause in the darker accent, the word before a
    /// light pause in the secondary text color. Both pass contrast in every theme (check_theme_contrast.py),
    /// and they stay distinct where a theme's bar color is its accent.
    private var gurmukhi: AttributedString {
        let g = ReaderLogic.displayGurmukhi(line.g)
        guard settings.showVisraam, line.v != nil else { return AttributedString(ReaderLogic.keepingDandasAttached(g)) }
        let words = ReaderLogic.words(g, visraam: line.v)
        var text = AttributedString()
        for (i, word) in words.enumerated() {
            var piece = AttributedString(ReaderLogic.unbroken(word.text))
            switch word.pause {
            case .main: piece.foregroundColor = theme.highlightBarColor
            case .light: piece.foregroundColor = theme.secondaryTextColor
            case nil: break
            }
            text += piece
            if i < words.count - 1 { text += AttributedString(ReaderLogic.space(before: words[i + 1].text)) }
        }
        return text
    }

    private var translation: String? {
        let language = settings.translationLanguage
        guard !language.isEmpty else { return nil }
        return ReaderLogic.translation(in: line, language: language,
                                       preferred: settings.preferredTranslators[language],
                                       order: library.translatorOptions(language).map(\.key))?.text
    }
}

/// The reading options, in the reader's toolbar: letters, pause marks, translation and translator,
/// and text size. The same choices are in Settings.
struct ReaderOptionsMenu: View {
    let library: LibraryData
    @Bindable var settings: AppSettings
    /// The lines on screen. The translator picker lists only translators these lines have.
    let lines: [Line]
    /// The voices for what's on screen, so every choice is in one place too (Nikhil, Nov 29). Empty where
    /// there's no recording or only one voice.
    var voice: String = ""
    var voices: [VoiceChoice] = []
    var onChooseVoice: (Int) -> Void = { _ in }

    var body: some View {
        Menu {
            Section("Under each line") {
                Toggle("Roman letters", isOn: $settings.showRoman)
                Toggle("Hindi letters", isOn: $settings.showHindi)
                Toggle("Word meanings (Punjabi)", isOn: $settings.showWordMeanings)
            }
            Toggle("Pause marks", isOn: $settings.showVisraam)
            Picker("Translation", selection: $settings.translationLanguage) {
                Text("English").tag("en")
                Text("Hindi").tag("hi")
                Text("Punjabi").tag("pu")
                Text("None").tag("")
            }
            let present = ReaderLogic.translatorKeys(in: lines, language: settings.translationLanguage)
            let options = library.translatorOptions(settings.translationLanguage).filter { present.contains($0.key) }
            if options.count > 1 {
                Picker("Translator", selection: translatorBinding(options)) {
                    ForEach(options, id: \.key) { Text($0.name).tag($0.key) }
                }
            }
            if voices.count > 1 {
                Section("Voice") {
                    VoiceChoices(voice: voice, voices: voices, onChoose: onChooseVoice)
                }
            }
            Section("Text size") {
                Button("Larger", systemImage: "plus") { settings.changeFontSize(by: 2) }
                    .disabled(settings.fontSize >= AppSettings.fontSizeRange.upperBound)
                Button("Smaller", systemImage: "minus") { settings.changeFontSize(by: -2) }
                    .disabled(settings.fontSize <= AppSettings.fontSizeRange.lowerBound)
            }
        } label: {
            Image(systemName: "textformat.size")
        }
        .accessibilityLabel("Reading options")
    }

    private func translatorBinding(_ options: [(key: String, name: String)]) -> Binding<String> {
        let language = settings.translationLanguage
        return Binding(
            get: {
                // The line text falls back the same way when the chosen translator isn't on this screen.
                let preferred = settings.preferredTranslators[language]
                return options.contains { $0.key == preferred } ? preferred ?? "" : options.first?.key ?? ""
            },
            set: { settings.preferredTranslators[language] = $0 }
        )
    }
}

/// The four tradition lengths with what each means (spec 3.6). Used in Settings and from a bani.
struct TraditionLengthPicker: View {
    @Bindable var settings: AppSettings
    let theme: AppTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(TraditionLength.allCases) { length in
                Button {
                    settings.traditionLength = length
                } label: {
                    HStack(alignment: .top) {
                        Image(systemName: settings.traditionLength == length ? "largecircle.fill.circle" : "circle")
                            .foregroundStyle(settings.traditionLength == length ? theme.accentColor : theme.secondaryTextColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(length.label)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(theme.primaryTextColor)
                            Text(length.detail)
                                .font(.caption)
                                .foregroundStyle(theme.secondaryTextColor)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(settings.traditionLength == length ? .isSelected : [])
            }
        }
    }
}

/// Shown above a reader's player when something else is playing, so there's always a way to stop it.
struct PlayingElsewhereStrip: View {
    let playback: PlaybackService
    let theme: AppTheme

    var body: some View {
        if let other = playback.now {
            HStack {
                Image(systemName: "speaker.wave.2.fill")
                    .foregroundStyle(theme.accentColor)
                Text("Playing: \(other.title)")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryTextColor)
                    .lineLimit(1)
                Spacer()
                Button("Pause") { playback.pause() }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.accentColor)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(theme.cardBackgroundColor)
        }
    }
}

/// A voice in the player's picker.
struct VoiceChoice: Identifiable, Hashable {
    let id: Int
    let name: String
}
