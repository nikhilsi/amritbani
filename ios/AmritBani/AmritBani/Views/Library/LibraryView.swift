import SwiftUI

/// The home screen: four ways in (spec 3.1). Names and menus are English first, with the Gurmukhi
/// under them. Search, Favorites, the Hukamnama and Continue arrive in later steps.
struct LibraryView: View {
    let library: LibraryData
    let dataService: DataService
    let themeManager: ThemeManager
    let settings: AppSettings
    let playback: PlaybackService
    let hukamnama: HukamnamaService
    let navigate: (Route) -> Void

    @State private var showGoToAng = false
    @State private var showGoToPage = false

    var theme: AppTheme { themeManager.currentTheme }

    var body: some View {
        List {
            Section {
                header
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            if let book = continueBook {
                Section {
                    NavigationLink(value: Route.page(book.source, book.page)) {
                        HStack(spacing: 12) {
                            Image(systemName: playback.isPlaying && playback.setKey == book.key ? "speaker.wave.2.fill" : "play.circle")
                                .font(.title2)
                                .foregroundStyle(theme.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Continue")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(theme.accentColor)
                                Text(book.source == "G" ? "Sri Guru Granth Sahib Ji, Ang \(book.page)" : "Dasam Granth, page \(book.page)")
                                    .font(.headline)
                                    .foregroundStyle(theme.primaryTextColor)
                                Text(book.line.r.isEmpty ? ReaderLogic.displayGurmukhi(book.line.g) : book.line.r)
                                    .font(.footnote)
                                    .foregroundStyle(theme.secondaryTextColor)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listRowBackground(theme.cardBackgroundColor)
            } else if let id = playback.lastBani, let summary = dataService.baniSummary(id: id) {
                Section {
                    NavigationLink(value: continueRoute(bani: id)) {
                        HStack(spacing: 12) {
                            Image(systemName: playback.isPlaying && playback.now?.baniId == id ? "speaker.wave.2.fill" : "play.circle")
                                .font(.title2)
                                .foregroundStyle(theme.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(continueSetName.map { "Continue \($0)" } ?? "Continue")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(theme.accentColor)
                                Text(summary.englishName)
                                    .font(.headline)
                                    .foregroundStyle(theme.primaryTextColor)
                                if let lineId = playback.places.place(forBani: id)?.lineId, let line = dataService.line(id: lineId) {
                                    Text(line.r.isEmpty ? ReaderLogic.displayGurmukhi(line.g) : line.r)
                                        .font(.footnote)
                                        .foregroundStyle(theme.secondaryTextColor)
                                        .lineLimit(1)
                                } else if let seconds = playback.places.place(forBani: id)?.seconds, seconds >= 1 {
                                    // A recording with no line timings: the time (step 9 review, finding 11).
                                    Text(String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60))
                                        .font(.footnote)
                                        .foregroundStyle(theme.secondaryTextColor)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listRowBackground(theme.cardBackgroundColor)
            }

            if let today = hukamnama.current {
                Section {
                    NavigationLink(value: Route.hukamnama) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Hukamnama · \(today.dayName)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(theme.accentColor)
                            if let line = hukamnamaLine(today) {
                                Text(ReaderLogic.keepingDandasAttached(ReaderLogic.displayGurmukhi(line.g)))
                                    .font(GurmukhiFont.font(size: 18 * settings.dynamicTypeScale))
                                    .foregroundStyle(theme.primaryTextColor)
                                    .lineLimit(2)
                                if !line.r.isEmpty {
                                    Text(line.r)
                                        .font(.footnote)
                                        .foregroundStyle(theme.secondaryTextColor)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listRowBackground(theme.cardBackgroundColor)
            }

            Section {
                ForEach(library.sets) { set in
                    NavigationLink(value: Route.set(set.key)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(set.name)
                                .font(.headline)
                                .foregroundStyle(theme.primaryTextColor)
                            Text(set.banis.compactMap { dataService.baniSummary(id: $0)?.englishName }.joined(separator: " · "))
                                .font(.subheadline)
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
                    labelRow(title: "All banis", detail: "\(library.banis.count)")
                }
            } header: {
                sectionHeader("Banis", system: "book")
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                NavigationLink(value: Route.favorites) {
                    labelRow(title: "Favorites", detail: settings.favoriteLines.isEmpty ? "" : "\(settings.favoriteLines.count)")
                }
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                NavigationLink(value: Route.raags) {
                    labelRow(title: "Browse by raag", detail: "1430 angs")
                }
                goToButton("Go to an ang") { showGoToAng = true }
                    .goToPageAlert(isPresented: $showGoToAng, source: "G", navigate: navigate)
            } header: {
                sectionHeader("Sri Guru Granth Sahib Ji", system: "books.vertical")
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                NavigationLink(value: Route.dasam) {
                    labelRow(title: "Browse by composition", detail: "1428 pages")
                }
                goToButton("Go to a page") { showGoToPage = true }
                    .goToPageAlert(isPresented: $showGoToPage, source: "D", navigate: navigate)
            } header: {
                sectionHeader("Dasam Granth", system: "book.closed")
            }
            .listRowBackground(theme.cardBackgroundColor)
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .task { await hukamnama.refresh() }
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
                HStack(spacing: 16) {
                    NavigationLink(value: Route.search) {
                        Image(systemName: "magnifyingglass")
                    }
                    .accessibilityLabel("Search")
                    NavigationLink(value: Route.settings) {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
        }
    }

    /// The Hukamnama's first line that isn't a heading. Book lines carry no heading mark, so a heading is
    /// told by its words: it names the Guru (ਮਹਲਾ, ਮਃ) or the house (ਘਰੁ), starts with ਰਾਗੁ or ਸਲੋਕ, or
    /// has three words or fewer (step 9 review, finding 7: long headings passed the word count alone).
    private func hukamnamaLine(_ h: HukamnamaService.Hukamnama) -> Line? {
        let lines = h.lineIds.prefix(6).compactMap { dataService.line(id: $0) }
        func isHeading(_ l: Line) -> Bool {
            let words = l.g.split(separator: " ").map(String.init)
            let lettered = words.filter { w in w.unicodeScalars.contains { (0x0A05...0x0A39).contains($0.value) } }
            if lettered.count <= 3 { return true }
            if words.contains(where: { ["ਮਹਲਾ", "ਮਃ", "ਘਰੁ"].contains($0) }) { return true }
            return ["ਰਾਗੁ", "ਸਲੋਕ"].contains { l.g.hasPrefix($0) }
        }
        return lines.first { !isHeading($0) } ?? lines.first
    }

    /// The set the last thing played belonged to, by name, for the Continue row.
    private var continueSetName: String? {
        playback.lastSet.flatMap { key in library.sets.first { $0.key == key }?.name }
    }

    /// Continue opens the set's player when the last thing played was in a set, else the bani.
    private func continueRoute(bani: Int) -> Route {
        if let key = playback.lastSet, library.sets.contains(where: { $0.key == key }) { return .setPlayer(key, nil) }
        return .bani(bani)
    }

    /// The whole book played last, with its line and that line's page (spec 3.4): the line playing while
    /// it plays, so the row keeps up, else the saved line (step 8 review, findings 1 and 8).
    private var continueBook: (key: String, source: String, page: Int, line: Line)? {
        guard let key = playback.lastSet, key.hasPrefix("book.") else { return nil }
        let source = String(key.dropFirst("book.".count))
        let playingHere = playback.setKey == key ? playback.playingLineId : nil
        guard let lineId = playingHere ?? playback.places.place(forSet: key)?.place.lineId,
              let place = dataService.index?.locate(lineId), let line = dataService.line(id: lineId) else { return nil }
        return (key, source, place.page, line)
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text("ਅੰਮ੍ਰਿਤ ਬਾਣੀ")
                .font(GurmukhiFont.font(size: 34, weight: 500))
                .foregroundStyle(theme.primaryTextColor)
            Text("AmritBani")
                .font(.headline)
                .foregroundStyle(theme.secondaryTextColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("AmritBani")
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

    private func goToButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: "number")
                .font(.headline)
                .foregroundStyle(theme.accentColor)
        }
    }
}
