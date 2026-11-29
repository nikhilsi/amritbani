import SwiftUI

/// Search every line of both books, offline (spec 3.1): by the first letter of each word (Gurmukhi or
/// Roman letters), by words in Roman letters, or by English words. A result opens its page at the line.
struct SearchView: View {
    let dataService: DataService
    let settings: AppSettings
    let theme: AppTheme

    @State private var query = ""
    @AppStorage("searchMode") private var mode: SearchLogic.Mode = .firstLetters
    @State private var logic: SearchLogic?
    @State private var hits: [Int] = []
    @State private var done = false
    /// The search index couldn't be read (review, finding 9): say so instead of spinning.
    @State private var unavailable = false

    private var prompt: String {
        switch mode {
        case .firstLetters: "First letters, like ਸਸਨਹ or ssnh"
        case .roman: "Words in Roman letters"
        case .english: "English words"
        }
    }

    var body: some View {
        List {
            Section {
                Picker("Search by", selection: $mode) {
                    Text("First letters").tag(SearchLogic.Mode.firstLetters)
                    Text("Roman").tag(SearchLogic.Mode.roman)
                    Text("English").tag(SearchLogic.Mode.english)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            if logic == nil && unavailable {
                Text("Search isn't available in this build.")
                    .foregroundStyle(theme.secondaryTextColor)
                    .listRowBackground(Color.clear)
            } else if logic == nil {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            } else if done && hits.isEmpty && !query.trimmingCharacters(in: .whitespaces).isEmpty {
                Text("No lines found")
                    .foregroundStyle(theme.secondaryTextColor)
                    .listRowBackground(Color.clear)
            }
            Section {
                ForEach(hits, id: \.self) { id in
                    NavigationLink(value: Route.line(id)) {
                        LineRow(lineId: id, dataService: dataService, settings: settings, theme: theme)
                    }
                }
            }
            .listRowBackground(theme.cardBackgroundColor)
        }
        .scrollContentBackground(.hidden)
        .background(theme.backgroundColor)
        .navigationTitle("Search")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: prompt)
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .task {
            logic = await dataService.searchLogic()
            unavailable = logic == nil
            #if DEBUG
            // Test aid: launch with "-ABQuery <text>" to search for it.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-ABQuery"), i + 1 < args.count { query = args[i + 1] }
            #endif
        }
        .task(id: "\(mode.rawValue)|\(query)|\(logic != nil)") {
            done = false        // no "No lines found" from the last search while this one runs (review, finding 9)
            // A short pause so each keystroke doesn't start a search of 128,000 lines.
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled, let logic else { return }
            let q = query, m = mode
            let found = await Task.detached(priority: .userInitiated) { logic.search(q, mode: m).map { logic.ids[$0] } }.value
            guard !Task.isCancelled else { return }
            hits = found
            done = true
        }
    }
}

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
                if !line.r.isEmpty {
                    Text(line.r)
                        .font(.footnote)
                        .foregroundStyle(theme.secondaryTextColor)
                        .lineLimit(2)
                }
            }
            if let place {
                Text(place.source == "G" ? "Ang \(place.page)" : "Dasam Granth, page \(place.page)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.accentColor)
            }
        }
        .padding(.vertical, 2)
        // VoiceOver reads the Roman letters and the place, as in the readers (spec 3.2).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([line?.r ?? "", place.map { $0.source == "G" ? "Ang \($0.page)" : "Dasam Granth, page \($0.page)" } ?? ""]
            .filter { !$0.isEmpty }.joined(separator: ". "))
    }
}
