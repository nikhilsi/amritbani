import SwiftUI

/// The home screen: four ways in (spec 3.1). Search, Favorites, the Hukamnama and Continue arrive in later steps.
struct LibraryView: View {
    let library: LibraryData
    let dataService: DataService
    let themeManager: ThemeManager
    let settings: AppSettings

    var theme: AppTheme { themeManager.currentTheme }

    /// Raag sections in book order, without BaniDB's "No Raag" row.
    private var raags: [Raag] {
        library.raags.filter { $0.angs != nil && $0.raagID != 0 }.sorted { ($0.angs?.lowerBound ?? 0) < ($1.angs?.lowerBound ?? 0) }
    }

    var body: some View {
        List {
            Section {
                header
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            Section {
                ForEach(library.sets) { set in
                    NavigationLink(value: Route.set(set.key)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(set.name)
                                .font(.headline)
                                .foregroundStyle(theme.primaryTextColor)
                            Text(set.banis.compactMap { dataService.baniSummary(id: $0)?.g }.joined(separator: " · "))
                                .font(GurmukhiFont.font(size: 15))
                                .foregroundStyle(theme.secondaryTextColor)
                                .lineLimit(2)
                        }
                        .padding(.vertical, 2)
                    }
                }
            } header: {
                sectionHeader("Sets", system: "sunrise")
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                NavigationLink(value: Route.allBanis) {
                    labelRow(title: "All banis", detail: "\(library.banis.count) banis")
                }
            } header: {
                sectionHeader("Banis", system: "book")
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                ForEach(raags) { raag in
                    NavigationLink(value: Route.raag(raag.raagID)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(raag.unicode ?? "")
                                    .font(GurmukhiFont.font(size: 19))
                                    .foregroundStyle(theme.primaryTextColor)
                                Text(raag.english ?? "")
                                    .font(.subheadline)
                                    .foregroundStyle(theme.secondaryTextColor)
                            }
                            Spacer()
                            if let angs = raag.angs {
                                Text("Angs \(angs.lowerBound) to \(angs.upperBound)")
                                    .font(.caption)
                                    .foregroundStyle(theme.secondaryTextColor)
                            }
                        }
                    }
                }
            } header: {
                sectionHeader("Sri Guru Granth Sahib Ji", system: "books.vertical")
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                NavigationLink(value: Route.dasam) {
                    labelRow(title: "Dasam Granth", detail: "\(dataService.version?.lines["D"] ?? 0) lines")
                }
            } header: {
                sectionHeader("Dasam Granth", system: "book.closed")
            }
            .listRowBackground(theme.cardBackgroundColor)
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .navigationTitle("AmritBani")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink(value: Route.help) {
                    Image(systemName: "questionmark.circle")
                }
                .accessibilityLabel("Help")
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.settings) {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Settings")
            }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("ਅੰਮ੍ਰਿਤ ਬਾਣੀ")
                .font(GurmukhiFont.font(size: 34, weight: 500))
                .foregroundStyle(theme.primaryTextColor)
            Text("Read along while the paath plays")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryTextColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }

    private func sectionHeader(_ title: String, system: String) -> some View {
        Label(title, systemImage: system)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(theme.accentColor)
            .textCase(nil)
    }

    private func labelRow(title: String, detail: String) -> some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(theme.primaryTextColor)
            Spacer()
            Text(detail)
                .font(.caption)
                .foregroundStyle(theme.secondaryTextColor)
        }
    }
}

/// Every bani BaniDB lists. Groups come from the library file once they are filled in (spec 3.1).
struct BaniListView: View {
    let library: LibraryData?
    let theme: AppTheme

    var body: some View {
        List(library?.banis ?? []) { bani in
            NavigationLink(value: Route.bani(bani.id)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(bani.g ?? "")
                        .font(GurmukhiFont.font(size: 19))
                        .foregroundStyle(theme.primaryTextColor)
                    Text(bani.r ?? "")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryTextColor)
                }
            }
            .listRowBackground(theme.cardBackgroundColor)
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .navigationTitle("Banis")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Stands in for screens that arrive in a later build step.
struct ComingSoonView: View {
    let theme: AppTheme
    let title: String
    let note: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "hammer")
                .font(.system(size: 36))
                .foregroundStyle(theme.accentColor)
            Text(note)
                .font(.subheadline)
                .foregroundStyle(theme.secondaryTextColor)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundColor)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
