import SwiftUI

/// Today's Hukamnama (spec 3.1): the shabad's lines from the bundle, the day it's for, and its ang.
struct HukamnamaView: View {
    let hukamnama: HukamnamaService.Hukamnama
    /// Why an older one is shown: today's isn't out, or the phone couldn't ask. Nil while the app is asking.
    var note: HukamnamaLogic.Note? = nil
    /// Asks for today's when the screen opens: Amritsar's day may have changed since the app did.
    var refresh: () async -> Void = {}
    let library: LibraryData
    let dataService: DataService
    let settings: AppSettings
    let theme: AppTheme

    private var items: [ReaderItem] { ReaderLogic.items(hukamnama.lineIds.compactMap { dataService.line(id: $0) }) }
    private var place: (source: String, page: Int)? { hukamnama.lineIds.first.flatMap { dataService.index?.locate($0) } }
    private var size: CGFloat { CGFloat(settings.scaledFontSize) }
    @State private var showOptions = false
    @State private var sharing: ShareItem?

    /// Where a line is, on a shared card, as its page says it. By line: one shabad in five runs onto a second ang.
    private func sharePlace(_ line: Line) -> String {
        guard let place = dataService.index?.locate(line.id) ?? place else { return String(localized: "Hukamnama from Sri Harmandir Sahib") }
        return place.source == "G" ? String(localized: "Sri Guru Granth Sahib Ji, Ang \(String(place.page))") : String(localized: "Dasam Granth, page \(String(place.page))")
    }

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
                    if let note {
                        Text(note == .offline ? "This is the newest one AmritBani has. A new one comes when the \(UIDevice.current.model) is online."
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
                        .contentShape(Rectangle())
                        // Favorites and Share, as on every other line. Playing is on its ang, below.
                        .modifier(LineMenu(line: item.line, place: sharePlace(item.line), library: library, settings: settings, theme: theme,
                                           onPlay: nil, sharing: $sharing))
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
        .task { await refresh() }
        .sheet(item: $sharing) { ShareSheet(item: $0) }
        .screenTitle("Hukamnama", theme: theme)
        .appToolbar(gear: .options { showOptions = true })
        .sheet(isPresented: $showOptions) {
            ReadingOptionsSheet(library: library, settings: settings, options: ReadingOptions(lines: items.map(\.line)), theme: theme)
        }
    }
}
