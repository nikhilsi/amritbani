import SwiftUI

/// One ang of Sri Guru Granth Sahib Ji or one page of the Dasam Granth (spec 3.1, 3.2).
/// Swipe sideways or use the buttons at the bottom to turn the page.
struct PageReaderView: View {
    let source: String
    let library: LibraryData
    let dataService: DataService
    let theme: AppTheme
    @Bindable var settings: AppSettings

    @State private var number: Int

    init(source: String, start: Int, library: LibraryData, dataService: DataService, theme: AppTheme, settings: AppSettings) {
        self.source = source
        self.library = library
        self.dataService = dataService
        self.theme = theme
        self.settings = settings
        _number = State(initialValue: start)
    }

    private var lastPage: Int { ReaderLogic.pageCount[source] ?? 1 }
    private var isGranth: Bool { source == "G" }
    private var size: CGFloat { CGFloat(settings.scaledFontSize) }
    private var items: [ReaderItem] { ReaderLogic.items(dataService.page(source: source, number: number)?.lines ?? []) }

    /// Raag names on this ang, or the Dasam Granth composition this page belongs to.
    private var context: String {
        if isGranth {
            return ReaderLogic.raags(forAng: number, in: library.raags).compactMap(\.e).joined(separator: " · ")
        }
        return ReaderLogic.composition(forPage: number, in: library.dasamCompositions)?.name ?? ""
    }

    private var title: String { isGranth ? "Ang \(number)" : "Page \(number)" }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    VStack(spacing: 4) {
                        Text(isGranth ? "Sri Guru Granth Sahib Ji" : "Dasam Granth")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(theme.accentColor)
                        Text(title)
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(theme.primaryTextColor)
                        if !context.isEmpty {
                            Text(context)
                                .font(.subheadline)
                                .foregroundStyle(theme.secondaryTextColor)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
                    .id("top")

                    ForEach(items) { item in
                        GurbaniLineView(item: item, library: library, settings: settings, theme: theme)
                            .padding(.top, item.shabadBreak ? size * 1.3 : size * 0.7)
                    }

                    pageButtons
                        .padding(.top, 36)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: number) { _, _ in
                proxy.scrollTo("top", anchor: .top)
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 40)
                .onEnded { value in
                    let dx = value.translation.width, dy = value.translation.height
                    guard abs(dx) > 80, abs(dx) > abs(dy) * 1.5 else { return }
                    turn(dx < 0 ? 1 : -1)
                }
        )
        .background(theme.backgroundColor)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ReaderOptionsMenu(library: library, settings: settings, lines: items.map(\.line))
            }
        }
    }

    private var pageButtons: some View {
        HStack {
            Button {
                turn(-1)
            } label: {
                Label(isGranth ? "Ang \(number - 1)" : "Page \(number - 1)", systemImage: "chevron.left")
            }
            .disabled(number <= 1)
            .opacity(number <= 1 ? 0 : 1)
            Spacer()
            Button {
                turn(1)
            } label: {
                HStack(spacing: 4) {
                    Text(isGranth ? "Ang \(number + 1)" : "Page \(number + 1)")
                    Image(systemName: "chevron.right")
                }
            }
            .disabled(number >= lastPage)
            .opacity(number >= lastPage ? 0 : 1)
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(theme.accentColor)
    }

    private func turn(_ step: Int) {
        let next = number + step
        guard (1...lastPage).contains(next) else { return }
        number = next
    }
}
