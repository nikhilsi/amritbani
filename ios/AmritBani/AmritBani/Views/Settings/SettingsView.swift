import SwiftUI

struct SettingsView: View {
    @Environment(FamilyVoiceStore.self) private var familyVoices
    let themeManager: ThemeManager
    @Bindable var settings: AppSettings
    let library: LibraryData?

    var theme: AppTheme { themeManager.currentTheme }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                languageRow
                divider
                ThemePickerView(themeManager: themeManager)
                divider
                FontSizeView(settings: settings, theme: theme)
                divider
                toggleRow(String(localized: "Highlight each word"), detail: String(localized: "While the paath plays"), isOn: $settings.highlightWords)
                divider

                VStack(alignment: .leading, spacing: 16) {
                    Text("Under each line")
                        .font(.headline)
                        .foregroundStyle(theme.primaryTextColor)
                    toggleRow(String(localized: "Roman letters"), detail: String(localized: "Gurbani in Roman letters"), isOn: $settings.showRoman)
                    toggleRow(String(localized: "Hindi letters"), detail: String(localized: "Gurbani in Hindi letters"), isOn: $settings.showHindi)
                    toggleRow(String(localized: "Word meanings"), detail: String(localized: "Punjabi meanings of each word"), isOn: $settings.showWordMeanings)
                    toggleRow(String(localized: "Pause marks"), detail: String(localized: "Colored words show where to pause"), isOn: $settings.showVisraam)
                }
                divider

                VStack(alignment: .leading, spacing: 12) {
                    Text("Translation")
                        .font(.headline)
                        .foregroundStyle(theme.primaryTextColor)
                    HStack(spacing: 0) {
                        segment("en", label: String(localized: "English"))
                        segment("hi", label: String(localized: "Hindi"))
                        segment("pu", label: String(localized: "Punjabi"))
                        segment("", label: String(localized: "None"))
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

                navRow(String(localized: "Downloads"), detail: String(localized: "Keep reciters and whole books on this \(UIDevice.current.model)"), route: .downloads)
                // Family voices (#667): shown once there's one; they're added from a bani's voice choice.
                if !familyVoices.recordings.isEmpty {
                    navRow(String(localized: "Family voices"), detail: String(localized: "Recordings your family made"), route: .familyVoices)
                }
                navRow(String(localized: "About AmritBani"), detail: String(localized: "Credits, sources and privacy"), route: .about)
                navRow(String(localized: "Help"), detail: String(localized: "How each part of the app works"), route: .help)
                #if DEBUG
                navRow(String(localized: "Character check"), detail: String(localized: "Every character in the text, drawn in Sant Lipi"), route: .characterCheck)
                #endif
            }
            .padding()
        }
        .background(theme.backgroundColor)
        .screenTitle("Settings", theme: theme)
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
                    ForEach(options, id: \.key) { Text(localizedName($0.name)).tag($0.key) }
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
                Text(verbatim: title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.primaryTextColor)
                Text(verbatim: detail)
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
                .padding(.vertical, 8)                          // room around a word that wraps at the largest sizes
                .frame(maxWidth: .infinity, minHeight: 44)     // the whole segment is the tap area (the sweep, #714)
                .background(selected ? theme.accentColor : Color.clear)
                .foregroundStyle(selected ? theme.onAccentColor : theme.secondaryTextColor)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The app's language: English, Punjabi or Hindi (spec 3.1). iOS keeps the choice in its own Settings,
    /// so the row opens AmritBani's page there, where Language is.
    private var languageRow: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Language")
                        .font(.headline)
                        .foregroundStyle(theme.primaryTextColor)
                    Text("\(languageName). Opens iOS Settings, where you can choose English, ਪੰਜਾਬੀ or हिन्दी.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                    // iOS shows an app's Language choice only when the phone has more than one preferred
                    // language (#660). The hint always shows: a language picked for AmritBani alone narrows
                    // Locale.preferredLanguages to that one, and iOS lets the app read neither its own
                    // choice nor the phone's list, so the app can't tell when the hint is needed (checked in
                    // the Simulator, Dec 1, word highlight review finding 9).
                    Text("To see Punjabi or Hindi here, add it to your iPhone first. Open the iPhone's Settings and go to General, then Language & Region. Tap Add Language. Keep your current language when the iPhone asks.")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryTextColor)
                }
                Spacer()
                Image(systemName: "arrow.up.forward.app")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryTextColor)
            }
        }
        .buttonStyle(.plain)
    }

    /// The app's language, named in itself: English, ਪੰਜਾਬੀ, हिन्दी.
    private var languageName: String {
        Locale(identifier: AppLanguage.code).localizedString(forLanguageCode: AppLanguage.code)?.capitalized ?? "English"
    }

    private func navRow(_ title: String, detail: String, route: Route) -> some View {
        NavigationLink(value: route) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: title)
                        .font(.headline)
                        .foregroundStyle(theme.primaryTextColor)
                    Text(verbatim: detail)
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
