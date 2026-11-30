import SwiftUI

/// Favorite lines, the newest first (spec 3.8). A line opens in its page; swipe to remove one.
struct FavoritesView: View {
    let dataService: DataService
    @Bindable var settings: AppSettings
    let theme: AppTheme

    var body: some View {
        Group {
            if settings.favoriteLines.isEmpty {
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
                    ForEach(settings.favoriteLines.filter { dataService.line(id: $0) != nil }, id: \.self) { id in
                        if dataService.index?.locate(id) != nil {
                            NavigationLink(value: Route.line(id)) {
                                LineRow(lineId: id, dataService: dataService, settings: settings, theme: theme)
                            }
                        } else {
                            // A line only in a bani (a heading BaniDB keeps outside the books): shown, not opened.
                            LineRow(lineId: id, dataService: dataService, settings: settings, theme: theme)
                        }
                    }
                    .onDelete { settings.favoriteLines.remove(atOffsets: $0) }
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
