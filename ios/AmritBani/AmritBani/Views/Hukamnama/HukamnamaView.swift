import SwiftUI

/// Today's Hukamnama (spec 3.1): the shabad's lines from the bundle, the day it's for, and its ang.
struct HukamnamaView: View {
    let hukamnama: HukamnamaService.Hukamnama
    /// The last fetch failed, so an older one is shown for that reason, not because today's isn't out.
    var fetchFailed = false
    let library: LibraryData
    let dataService: DataService
    let settings: AppSettings
    let theme: AppTheme

    private var items: [ReaderItem] { ReaderLogic.items(hukamnama.lineIds.compactMap { dataService.line(id: $0) }) }
    private var place: (source: String, page: Int)? { hukamnama.lineIds.first.flatMap { dataService.index?.locate($0) } }
    private var size: CGFloat { CGFloat(settings.scaledFontSize) }
    @State private var showOptions = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                VStack(spacing: 4) {
                    Text("Hukamnama from Sri Harmandir Sahib")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.accentColor)
                    Text(hukamnama.dayName)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(theme.primaryTextColor)
                    if !hukamnama.dateMatches(HukamnamaService.amritsarToday()) {
                        Text(fetchFailed ? "This is the newest one AmritBani has. A new one comes when the \(UIDevice.current.model) is online."
                                         : "Today's hasn't been posted in Amritsar yet. This is the one before.")
                            .font(.footnote)
                            .foregroundStyle(theme.secondaryTextColor)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 16)
                .padding(.bottom, 8)

                ForEach(items) { item in
                    GurbaniLineView(item: item, library: library, settings: settings, theme: theme)
                        .padding(.top, item.shabadBreak ? size * 1.3 : size * 0.7)
                }

                if let place {
                    NavigationLink(value: Route.line(hukamnama.lineIds[0])) {
                        Label(place.source == "G" ? String(localized: "Open Ang \(String(place.page))") : String(localized: "Open page \(String(place.page))"), systemImage: "book")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(theme.accentColor)
                    }
                    .padding(.top, 28)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(theme.backgroundColor)
        .navigationTitle("Hukamnama")
        .navigationBarTitleDisplayMode(.inline)
        .appToolbar(gear: .options { showOptions = true })
        .sheet(isPresented: $showOptions) {
            ReadingOptionsSheet(library: library, settings: settings, options: ReadingOptions(lines: items.map(\.line)), theme: theme)
        }
    }
}
