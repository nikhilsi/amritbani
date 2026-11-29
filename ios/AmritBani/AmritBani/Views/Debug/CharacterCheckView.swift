import SwiftUI

/// Step 2's font check (spec 3.2): every character in the Gurbani text, drawn in Sant Lipi, rarest first,
/// each with a line where it appears. A missing glyph shows as an empty box or a question mark.
struct CharacterCheckView: View {
    let dataService: DataService
    let theme: AppTheme

    @State private var entries: [CharEntry] = []

    var body: some View {
        List {
            Section {
                Text("\(entries.count) characters in the text. Rarest first. Each line below the character is where it first appears.")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryTextColor)
            }
            .listRowBackground(Color.clear)

            ForEach(entries) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 14) {
                        Text(entry.char)
                            .font(GurmukhiFont.font(size: 40))
                            .foregroundStyle(theme.primaryTextColor)
                            .frame(width: 64, height: 64)
                            .background(theme.backgroundColor)
                            .cornerRadius(8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(entry.cp)  \(entry.name.capitalized)")
                                .font(.caption.monospaced())
                                .foregroundStyle(theme.primaryTextColor)
                            Text(entry.count == 1 ? "1 use" : "\(entry.count) uses")
                                .font(.caption)
                                .foregroundStyle(entry.count < 50 ? theme.accentColor : theme.secondaryTextColor)
                        }
                    }
                    Text(entry.exampleText)
                        .font(GurmukhiFont.font(size: 22))
                        .foregroundStyle(theme.primaryTextColor)
                    Text(exampleLabel(entry))
                        .font(.caption2)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                .padding(.vertical, 4)
                .listRowBackground(theme.cardBackgroundColor)
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .navigationTitle("Character check")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            entries = dataService.charset().sorted { $0.count < $1.count }
        }
    }

    private func exampleLabel(_ entry: CharEntry) -> String {
        switch entry.exampleSource {
        case "G": return "Sri Guru Granth Sahib Ji, ang \(entry.examplePage)"
        case "D": return "Dasam Granth, page \(entry.examplePage)"
        default:
            let name = dataService.baniSummary(id: entry.examplePage)?.g ?? "bani \(entry.examplePage)"
            return "A line found only in \(name), not in either book"
        }
    }
}
