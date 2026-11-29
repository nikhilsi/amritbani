import SwiftUI

struct SettingsView: View {
    let themeManager: ThemeManager
    @Bindable var settings: AppSettings
    let library: LibraryData?

    var theme: AppTheme { themeManager.currentTheme }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                ThemePickerView(themeManager: themeManager)
                divider
                FontSizeView(settings: settings, theme: theme)
                divider

                VStack(alignment: .leading, spacing: 16) {
                    Text("Under each line")
                        .font(.headline)
                        .foregroundStyle(theme.primaryTextColor)
                    toggleRow("Roman letters", detail: "Read aloud without knowing Gurmukhi", isOn: $settings.showRoman)
                    toggleRow("Hindi letters", detail: "The same, in Devanagari", isOn: $settings.showHindi)
                    toggleRow("Word meanings", detail: "Prof. Sahib Singh's Punjabi meanings, word by word", isOn: $settings.showWordMeanings)
                    toggleRow("Pause marks", detail: "Where to breathe when reading aloud", isOn: $settings.showVisraam)
                }
                divider

                VStack(alignment: .leading, spacing: 12) {
                    Text("Translation")
                        .font(.headline)
                        .foregroundStyle(theme.primaryTextColor)
                    HStack(spacing: 0) {
                        segment("en", label: "English")
                        segment("hi", label: "Hindi")
                        segment("pu", label: "Punjabi")
                        segment("", label: "None")
                    }
                    .background(theme.cardBackgroundColor)
                    .cornerRadius(8)
                    translatorChoice
                }
                divider

                VStack(alignment: .leading, spacing: 12) {
                    Text("Tradition length")
                        .font(.headline)
                        .foregroundStyle(theme.primaryTextColor)
                    Text("Rehras Sahib, Chaupai Sahib, Kirtan Sohila and Aarti are read at different lengths in different traditions. This sets both the text and the recording.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                    TraditionLengthPicker(settings: settings, theme: theme)
                }
                divider

                navRow("Downloads", detail: "Keep voices and whole books on this iPhone", route: .downloads)
                navRow("About AmritBani", detail: "Credits, sources and privacy", route: .about)
                navRow("Help", detail: "How each part of the app works", route: .help)
                #if DEBUG
                navRow("Character check", detail: "Every character in the text, drawn in Sant Lipi", route: .characterCheck)
                #endif
            }
            .padding()
        }
        .background(theme.backgroundColor)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.backgroundColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    /// The translator for the chosen language, when there's more than one (spec 3.6).
    @ViewBuilder
    private var translatorChoice: some View {
        let language = settings.translationLanguage
        let options = library?.translatorOptions(language) ?? []
        if options.count > 1 {
            HStack {
                Text("Translator")
                    .font(.subheadline)
                    .foregroundStyle(theme.primaryTextColor)
                Spacer()
                Picker("Translator", selection: Binding(
                    get: { settings.preferredTranslators[language] ?? options.first?.key ?? "" },
                    set: { settings.preferredTranslators[language] = $0 }
                )) {
                    ForEach(options, id: \.key) { Text($0.name).tag($0.key) }
                }
                .pickerStyle(.menu)
                .tint(theme.accentColor)
            }
        }
    }

    private var divider: some View {
        Divider().background(theme.secondaryTextColor.opacity(0.3))
    }

    private func toggleRow(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.primaryTextColor)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(theme.secondaryTextColor)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .tint(theme.accentColor)
                .labelsHidden()
        }
        .accessibilityElement(children: .combine)
    }

    private func segment(_ language: String, label: String) -> some View {
        let selected = settings.translationLanguage == language
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                settings.translationLanguage = language
            }
        } label: {
            Text(label)
                .font(.subheadline)
                .fontWeight(selected ? .semibold : .regular)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(selected ? theme.accentColor : Color.clear)
                .foregroundStyle(selected ? .white : theme.secondaryTextColor)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func navRow(_ title: String, detail: String, route: Route) -> some View {
        NavigationLink(value: route) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(theme.primaryTextColor)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryTextColor)
            }
        }
        .buttonStyle(.plain)
    }
}
