import SwiftUI

/// The banis in a set, in order (spec 3.1). Playing the set back to back arrives with the player.
struct SetView: View {
    let set: BaniSet
    let dataService: DataService
    let theme: AppTheme

    var body: some View {
        List(set.banis, id: \.self) { id in
            NavigationLink(value: Route.bani(id)) {
                BaniRow(summary: dataService.baniSummary(id: id), theme: theme)
            }
            .listRowBackground(theme.cardBackgroundColor)
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .navigationTitle(set.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Every bani, in the library file's groups (spec 3.1).
struct BaniListView: View {
    let library: LibraryData
    let dataService: DataService
    let theme: AppTheme

    var body: some View {
        List {
            ForEach(library.baniGroups) { group in
                Section {
                    ForEach(group.banis, id: \.self) { id in
                        NavigationLink(value: Route.bani(id)) {
                            BaniRow(summary: dataService.baniSummary(id: id), theme: theme)
                        }
                    }
                } header: {
                    Text(group.name)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.accentColor)
                        .textCase(nil)
                }
                .listRowBackground(theme.cardBackgroundColor)
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .navigationTitle("Banis")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A bani's English name with its Gurmukhi name under it (spec 3.1: English first for names).
struct BaniRow: View {
    let summary: BaniSummary?
    let theme: AppTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(summary?.englishName ?? "")
                .font(.headline)
                .foregroundStyle(theme.primaryTextColor)
            if let g = summary?.g {
                Text(g)
                    .font(GurmukhiFont.font(size: 16))
                    .foregroundStyle(theme.secondaryTextColor)
            }
        }
        .padding(.vertical, 2)
    }
}

/// Sri Guru Granth Sahib Ji by raag section, with a way to jump to any ang (spec 3.1).
struct RaagListView: View {
    let library: LibraryData
    let theme: AppTheme
    let navigate: (Route) -> Void

    @State private var showGoTo = false

    var body: some View {
        List {
            Section {
                Button {
                    showGoTo = true
                } label: {
                    Label("Go to an ang", systemImage: "number")
                        .font(.headline)
                        .foregroundStyle(theme.accentColor)
                }
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                ForEach(library.raags) { raag in
                    NavigationLink(value: Route.raag(raag.id)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(raag.e ?? "")
                                    .font(.headline)
                                    .foregroundStyle(theme.primaryTextColor)
                                Text(raag.g ?? "")
                                    .font(GurmukhiFont.font(size: 16))
                                    .foregroundStyle(theme.secondaryTextColor)
                            }
                            Spacer()
                            Text(angsLabel(raag.angRange))
                                .font(.caption)
                                .foregroundStyle(theme.secondaryTextColor)
                        }
                    }
                }
            }
            .listRowBackground(theme.cardBackgroundColor)
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .navigationTitle("Sri Guru Granth Sahib Ji")
        .navigationBarTitleDisplayMode(.inline)
        .goToPageAlert(isPresented: $showGoTo, source: "G", navigate: navigate)
    }
}

/// The angs of one raag section, as a grid of numbers (spec 3.1).
struct RaagView: View {
    let raag: Raag
    let theme: AppTheme

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text(raag.e ?? "")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(theme.primaryTextColor)
                    Text(raag.g ?? "")
                        .font(GurmukhiFont.font(size: 22))
                        .foregroundStyle(theme.secondaryTextColor)
                    Text(angsLabel(raag.angRange))
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                .multilineTextAlignment(.center)
                .padding(.top, 12)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 10)], spacing: 10) {
                    ForEach(Array(raag.angRange), id: \.self) { ang in
                        NavigationLink(value: Route.page("G", ang)) {
                            Text("\(ang)")
                                .font(.body.monospacedDigit())
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(theme.cardBackgroundColor)
                                .foregroundStyle(theme.primaryTextColor)
                                .cornerRadius(8)
                        }
                        .accessibilityLabel("Ang \(ang)")
                    }
                }
            }
            .padding()
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(theme.backgroundColor)
        .navigationTitle(raag.e ?? "Raag")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The Dasam Granth by composition, with a way to jump to any page (spec 3.1).
struct DasamView: View {
    let library: LibraryData
    let theme: AppTheme
    let navigate: (Route) -> Void

    @State private var showGoTo = false

    var body: some View {
        List {
            Section {
                Button {
                    showGoTo = true
                } label: {
                    Label("Go to a page", systemImage: "number")
                        .font(.headline)
                        .foregroundStyle(theme.accentColor)
                }
            }
            .listRowBackground(theme.cardBackgroundColor)

            Section {
                let compositions = library.dasamCompositions
                ForEach(Array(compositions.enumerated()), id: \.element.id) { i, composition in
                    let last = i + 1 < compositions.count ? max(composition.page, compositions[i + 1].page - 1) : (ReaderLogic.pageCount["D"] ?? 1428)
                    NavigationLink(value: Route.page("D", composition.page)) {
                        HStack {
                            Text(composition.name)
                                .font(.headline)
                                .foregroundStyle(theme.primaryTextColor)
                            Spacer()
                            Text(composition.page == last ? "Page \(last)" : "Pages \(composition.page) to \(last)")
                                .font(.caption)
                                .foregroundStyle(theme.secondaryTextColor)
                        }
                    }
                }
            }
            .listRowBackground(theme.cardBackgroundColor)
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .navigationTitle("Dasam Granth")
        .navigationBarTitleDisplayMode(.inline)
        .goToPageAlert(isPresented: $showGoTo, source: "D", navigate: navigate)
    }
}

func angsLabel(_ range: ClosedRange<Int>) -> String {
    range.lowerBound == range.upperBound ? "Ang \(range.lowerBound)" : "Angs \(range.lowerBound) to \(range.upperBound)"
}

/// Asks for an ang or page number and opens it.
private struct GoToPageAlert: ViewModifier {
    @Binding var isPresented: Bool
    let source: String
    let navigate: (Route) -> Void

    @State private var text = ""

    private var last: Int { ReaderLogic.pageCount[source] ?? 1 }

    func body(content: Content) -> some View {
        content.alert(source == "G" ? "Go to an ang" : "Go to a page", isPresented: $isPresented) {
            TextField("1 to \(last)", text: $text)
                .keyboardType(.numberPad)
            Button("Open") {
                if let n = Int(text.trimmingCharacters(in: .whitespaces)), (1...last).contains(n) {
                    navigate(.page(source, n))
                }
                text = ""
            }
            Button("Cancel", role: .cancel) { text = "" }
        } message: {
            Text(source == "G" ? "Sri Guru Granth Sahib Ji has 1430 angs." : "The Dasam Granth has 1428 pages.")
        }
    }
}

extension View {
    func goToPageAlert(isPresented: Binding<Bool>, source: String, navigate: @escaping (Route) -> Void) -> some View {
        modifier(GoToPageAlert(isPresented: isPresented, source: source, navigate: navigate))
    }
}
