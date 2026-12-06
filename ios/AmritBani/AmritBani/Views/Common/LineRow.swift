import SwiftUI

/// A line in a list (search results, favorites): the line in Gurmukhi, its Roman letters, and where it is.
struct LineRow: View {
    let lineId: Int
    let dataService: DataService
    let settings: AppSettings
    let theme: AppTheme

    var body: some View {
        let line = dataService.line(id: lineId)
        let place = dataService.index?.locate(lineId)
        VStack(alignment: .leading, spacing: 3) {
            if let line {
                Text(ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(line.g)))
                    .font(GurmukhiFont.font(size: 19 * settings.dynamicTypeScale))
                    .foregroundStyle(theme.primaryTextColor)
                if let under = line.lettersUnder {
                    Text(under)
                        .font(.footnote)
                        .foregroundStyle(theme.secondaryTextColor)
                        .lineLimit(2)
                        .accessibilityIdentifier("line.preview")   // two lines at most, on purpose: tapping opens the line
                }
            }
            if let place {
                Text(verbatim: place.source == "G" ? String(localized: "Ang \(String(place.page))") : String(localized: "Dasam Granth, page \(String(place.page))"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accentColor)
            }
        }
        .padding(.vertical, 2)
        // VoiceOver reads the Roman letters and the place, as in the readers (spec 3.2).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([line?.r ?? "", place.map { $0.source == "G" ? String(localized: "Ang \(String($0.page))") : String(localized: "Dasam Granth, page \(String($0.page))") } ?? ""]
            .filter { !$0.isEmpty }.joined(separator: ". "))
    }
}
