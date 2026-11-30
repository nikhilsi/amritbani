import SwiftUI

/// Favorite lines, the newest first (spec 3.8). A line opens in its page; swipe to remove one.
struct FavoritesView: View {
    let dataService: DataService
    @Bindable var settings: AppSettings
    let theme: AppTheme

    /// The favorites whose lines are in the data.
    private var shownFavorites: [Int] { settings.favoriteLines.filter { dataService.line(id: $0) != nil } }

    var body: some View {
        Group {
            if shownFavorites.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: "heart")
                        .font(.system(size: 44))
                        .foregroundStyle(theme.secondaryTextColor)
                    Text("No favorites yet")
                        .font(.headline)
                        .foregroundStyle(theme.primaryTextColor)
                    Text("Touch and hold any line. Then tap Add to Favorites.")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryTextColor)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(shownFavorites, id: \.self) { id in
                        if dataService.index?.locate(id) != nil {
                            NavigationLink(value: Route.line(id)) {
                                LineRow(lineId: id, dataService: dataService, settings: settings, theme: theme)
                            }
                        } else {
                            // A line only in a bani (a heading BaniDB keeps outside the books): shown, not opened.
                            LineRow(lineId: id, dataService: dataService, settings: settings, theme: theme)
                        }
                    }
                    .onDelete { offsets in
                        // By line, not by place: the list shown can skip lines missing from the data (review finding 2).
                        let gone = Set(offsets.map { shownFavorites[$0] })
                        settings.favoriteLines.removeAll { gone.contains($0) }
                    }
                    .listRowBackground(theme.cardBackgroundColor)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(theme.backgroundColor)
        .navigationTitle("Favorites")
        .navigationBarTitleDisplayMode(.inline)
    }
}
