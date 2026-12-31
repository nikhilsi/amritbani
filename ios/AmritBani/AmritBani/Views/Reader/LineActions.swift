import SwiftUI

/// What touch-and-hold on a line offers, in both readers (spec 3.8): play from it, keep it in Favorites,
/// share it as a card. A tap still plays.
struct LineMenu: ViewModifier {
    let line: Line
    /// Where the line is, for the card: "Sri Guru Granth Sahib Ji, Ang 1", or a bani's name.
    let place: String
    let library: LibraryData
    let settings: AppSettings
    let theme: AppTheme
    /// Nil where there's no recording to play.
    let onPlay: (() -> Void)?
    @Binding var sharing: ShareItem?
    /// Learn (#645): Learn from here, on a bani with a lesson.
    var onLearn: (() -> Void)? = nil
    /// Record this shabad (#804), on a book's page.
    var onRecord: (() -> Void)? = nil

    func body(content: Content) -> some View {
        content.contextMenu {
            if let onPlay {
                Button { onPlay() } label: { Label("Play from this line", systemImage: "play") }
            }
            if let onLearn {
                Button { onLearn() } label: { Label("Learn from here", systemImage: "graduationcap") }
            }
            if let onRecord {
                Button { onRecord() } label: { Label("Record this shabad", systemImage: "record.circle") }
            }
            Button {
                settings.toggleFavorite(line.id)
            } label: {
                settings.isFavorite(line.id)
                    ? Label("Remove from Favorites", systemImage: "heart.slash")
                    : Label("Add to Favorites", systemImage: "heart")
            }
            Button {
                sharing = ShareItem.make(line: line, place: place, library: library, settings: settings, theme: theme)
            } label: {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        }
    }
}

/// A line to share: the card as an image, and the same words as text.
struct ShareItem: Identifiable {
    let id = UUID()
    let image: UIImage?
    let text: String

    @MainActor
    static func make(line: Line, place: String, library: LibraryData, settings: AppSettings, theme: AppTheme) -> ShareItem {
        let translation = ReaderLogic.shownTranslation(in: line, language: settings.translationLanguage,
                                                       preferred: settings.preferredTranslators,
                                                       order: { library.translatorOptions($0).map(\.key) })
        let translator = translation.flatMap { t in library.translatorOptions(t.language).first { $0.key == t.key }?.name }
            .map(localizedName)
        let card = ShareCardView(line: line, place: place, translation: translation?.text, translator: translator,
                                 showRoman: settings.showRoman, showHindi: settings.showHindi, theme: theme)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        let text = ReaderLogic.shareText(line, roman: settings.showRoman, hindi: settings.showHindi, translation: translation?.text,
                                         translator: translator, place: place)
        return ShareItem(image: renderer.uiImage, text: text + "\n\n" + String(localized: "Shared from AmritBani"))
    }
}

/// The card: the line in Gurmukhi, its Roman and Hindi letters when they're on, its translation, where it is, and the app's name,
/// in the reader's theme (spec 3.8; GitaVani's card rebuilt for a Gurbani line).
struct ShareCardView: View {
    let line: Line
    let place: String
    let translation: String?
    let translator: String?
    let showRoman: Bool
    let showHindi: Bool
    let theme: AppTheme

    var body: some View {
        VStack(spacing: 18) {
            Text(place)
                .font(.system(size: 13, weight: .semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(theme.accentColor)
            // Every text takes the height it needs: left to the picture's own measuring, a line in Gurmukhi was cut
            // short with "..." in Punjabi and Hindi (found Dec 28).
            Text(ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(line.g)))
                .font(GurmukhiFont.font(size: 24))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(theme.primaryTextColor)
                .lineSpacing(6)
            if showRoman, !line.r.isEmpty {
                Text(line.r)
                    .font(.system(size: 14))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(theme.secondaryTextColor)
            }
            if showHindi, !line.h.isEmpty {
                Text(line.h)
                    .font(.system(size: 14.5))      // a little over the Roman letters, as in the readers
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(theme.secondaryTextColor)
            }
            if let translation {
                Rectangle()
                    .fill(theme.accentColor.opacity(0.3))
                    .frame(width: 60, height: 1)
                Text(ReaderLogic.displayGurmukhi(translation))
                    .font(.system(size: 15))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(theme.primaryTextColor)
                    .lineSpacing(4)
                if let translator {
                    Text(translator)
                        .font(.system(size: 11))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(theme.secondaryTextColor)
                }
            }
            Text("AmritBani")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(theme.accentColor)    // the full accent: at 70% it was about 2.9:1 (found in ShirdiVani's copy)
                .padding(.top, 6)
        }
        .padding(32)
        .frame(width: 480)
        .background(theme.backgroundColor)
    }
}

/// The system share sheet.
struct ShareSheet: UIViewControllerRepresentable {
    let item: ShareItem

    func makeUIViewController(context: Context) -> UIActivityViewController {
        var items: [Any] = []
        if let image = item.image { items.append(image) }
        items.append(item.text)
        return UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
