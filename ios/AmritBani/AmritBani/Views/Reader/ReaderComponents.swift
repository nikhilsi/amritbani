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
    /// The player, passed to the lit line only: the word being recited lights up inside it (#673). Only
    /// this view reads the word, so a new word redraws this one line, not the whole reader.
    var playback: PlaybackService? = nil

    private var size: CGFloat { CGFloat(settings.scaledFontSize) }
    /// The Roman and Hindi letters and the word meanings: the secondary text color, except on the lit line,
    /// where it falls below 4.5:1 against the highlight in three themes; there they take the primary color
    /// (review finding 5, check_theme_contrast.py).
    private var underColor: Color { lit ? theme.primaryTextColor : theme.secondaryTextColor }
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
                Text(underLine(line.r, script: .roman))
                    .font(.system(size: size * 0.7))
                    .foregroundStyle(underColor)
            }
            if settings.showHindi, !line.h.isEmpty {
                Text(underLine(line.h, script: .hindi))
                    .font(.system(size: size * 0.72))
                    .foregroundStyle(underColor)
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
                    .foregroundStyle(underColor)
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
        .accessibilityHidden(line.r.isEmpty && (translation ?? "").isEmpty)    // the ❁ separators (breaker finding 13)
        .accessibilityAddTraits(item.heading ? .isHeader : [])
        .accessibilityAddTraits(lit || marked ? .isSelected : [])
        .accessibilityIdentifier("gurbani.line")        // for UI tests (#714)
    }

    /// The Gurmukhi with pause marks: the word before a main pause in the bar color (close to the accent since Dec 5), the word before a
    /// light pause in the secondary text color. Both pass contrast in every theme (check_theme_contrast.py),
    /// and they stay distinct where a theme's bar color is its accent. The word being recited is drawn in
    /// the page's color on the bar's color (#673).
    private var gurmukhi: AttributedString {
        let g = ReaderLogic.displayGurmukhi(line.g)
        let visraam = settings.showVisraam && line.v != nil
        let words = ReaderLogic.words(g, visraam: visraam ? line.v : nil)
        let litAt = litPosition(words.map(\.text), script: .gurmukhi)
        guard visraam || litAt != nil else { return AttributedString(ReaderLogic.keepingDandasAttached(g)) }
        var text = AttributedString()
        for (i, word) in words.enumerated() {
            var piece = AttributedString(ReaderLogic.unbroken(word.text))
            if i == litAt {
                litStyle(&piece)
            } else {
                switch word.pause {
                case .main: piece.foregroundColor = theme.highlightBarColor
                case .light: piece.foregroundColor = theme.secondaryTextColor
                case nil: break
                }
            }
            text += piece
            if i < words.count - 1 { text += AttributedString(ReaderLogic.space(before: words[i + 1].text)) }
        }
        return text
    }

    /// The Roman or Hindi letters under the line, with the word being recited lit when its words line up
    /// with the Gurmukhi's.
    private func underLine(_ s: String, script: ReaderLogic.Script) -> AttributedString {
        let words = s.split(separator: " ").map(String.init)
        guard let litAt = litPosition(words, script: script) else { return AttributedString(s) }
        var text = AttributedString()
        for (i, word) in words.enumerated() {
            var piece = AttributedString(word)
            if i == litAt { litStyle(&piece) }
            text += piece
            if i < words.count - 1 { text += AttributedString(" ") }
        }
        return text
    }

    /// Which of these words to light, or nil: only on the lit line, with the setting on, when the entry's
    /// word times are as many as the line's spoken Gurmukhi words, and when this script's spoken words
    /// line up with them too.
    private func litPosition(_ words: [String], script: ReaderLogic.Script) -> Int? {
        guard lit, settings.highlightWords, let word = playback?.litWord else { return nil }
        let gurmukhi = ReaderLogic.spokenWordIndices(line.g.split(separator: " ").map(String.init), script: .gurmukhi).count
        guard word.count == gurmukhi else { return nil }
        return ReaderLogic.litWordPosition(words, script: script, spoken: word.index, count: word.count)
    }

    /// The word being recited: the page's color on the margin bar's color, at least 4.5:1 in every theme
    /// (check_theme_contrast.py).
    private func litStyle(_ piece: inout AttributedString) {
        piece.foregroundColor = theme.backgroundColor
        piece.backgroundColor = theme.highlightBarColor
    }

    private var translation: String? {
        ReaderLogic.shownTranslation(in: line, language: settings.translationLanguage,
                                     preferred: settings.preferredTranslators,
                                     order: { library.translatorOptions($0).map(\.key) })?.text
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
