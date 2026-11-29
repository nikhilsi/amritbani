import SwiftUI

/// A bani, top to bottom (spec 3.1, 3.2). For the four banis whose length varies by tradition, it shows
/// the length in use with a way to change it, and a one-time note the first time (spec 3.6).
struct BaniReaderView: View {
    let baniId: Int
    let library: LibraryData
    let dataService: DataService
    let theme: AppTheme
    @Bindable var settings: AppSettings

    @State private var items: [ReaderItem] = []
    @State private var lengthVaries = false
    @State private var loadFailed = false
    @State private var showLengthPicker = false
    @AppStorage("hasSeenLengthNote") private var hasSeenLengthNote = false

    private var summary: BaniSummary? { dataService.baniSummary(id: baniId) }
    private var name: String { summary?.englishName ?? "Bani" }
    private var size: CGFloat { CGFloat(settings.scaledFontSize) }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header
                if lengthVaries && !hasSeenLengthNote {
                    lengthNote
                }
                if loadFailed {
                    Text("This bani couldn't be read.")
                        .foregroundStyle(theme.secondaryTextColor)
                        .padding(.top, 24)
                } else if items.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
                ForEach(items) { item in
                    GurbaniLineView(item: item, library: library, settings: settings, theme: theme)
                        .padding(.top, item.shabadBreak ? size * 1.3 : size * 0.7)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 48)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(theme.backgroundColor)
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ReaderOptionsMenu(library: library, settings: settings, lines: items.map(\.line))
            }
        }
        .task(id: settings.traditionLength) {
            let result = await dataService.readerItems(baniId: baniId, lengthIndex: settings.traditionLength.flagIndex)
            // A newer length was picked while this one loaded: its own task will fill the screen.
            guard !Task.isCancelled else { return }
            guard let result else {
                loadFailed = true
                return
            }
            items = result.items
            lengthVaries = result.lengthVaries
        }
        .sheet(isPresented: $showLengthPicker) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti are read at different lengths in different traditions. This sets both the text and the recording.")
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryTextColor)
                        TraditionLengthPicker(settings: settings, theme: theme)
                    }
                    .padding()
                }
                .background(theme.backgroundColor)
                .navigationTitle("Tradition length")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showLengthPicker = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text(name)
                .font(.title2.weight(.semibold))
                .foregroundStyle(theme.primaryTextColor)
            if let gurmukhi = summary?.g {
                Text(gurmukhi)
                    .font(GurmukhiFont.font(size: 22 * settings.dynamicTypeScale))
                    .foregroundStyle(theme.secondaryTextColor)
            }
            if lengthVaries {
                Button {
                    showLengthPicker = true
                } label: {
                    Text("\(settings.traditionLength.label) length · Change")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(theme.accentColor)
                }
                .padding(.top, 2)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }

    /// Shown once, the first time someone opens a bani whose length varies (spec 3.6).
    private var lengthNote: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("This is the \(settings.traditionLength.label) length. Your tradition may recite more of \(name).")
                .font(.subheadline)
                .foregroundStyle(theme.primaryTextColor)
            HStack(spacing: 20) {
                Button("Change length") {
                    hasSeenLengthNote = true
                    showLengthPicker = true
                }
                .font(.subheadline.weight(.semibold))
                Button("OK") { hasSeenLengthNote = true }
                    .font(.subheadline)
            }
            .foregroundStyle(theme.accentColor)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.cardBackgroundColor)
        .cornerRadius(10)
        .padding(.vertical, 8)
    }
}
