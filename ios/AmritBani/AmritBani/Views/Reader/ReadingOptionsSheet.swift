import SwiftUI

/// What a reading screen's Options panel shows. One id for all, so a set's player can swap in the next
/// bani's options without closing the panel when the set moves on (review finding 4).
struct ReadingOptions: Identifiable {
    let id = "options"
    /// The lines on screen: the translator choice lists only translators these lines have.
    let lines: [Line]
    var voice = ""
    /// The voice playing, by number, when known: the check goes by it rather than the name.
    var voiceId: Int? = nil
    var voices: [VoiceChoice] = []
    var onChooseVoice: (Int) -> Void = { _ in }
    var showsLength = false
    /// Family voices (#667): Add a family voice, on a bani. It works on banis with no recording too.
    var onAddFamilyVoice: (() -> Void)? = nil
}

/// A reading screen's options in one place, under the gear (Nikhil, phone test round 4: one gear for
/// options, in place of the Aa menu): the voice, the letters and translation under each line, the text size
/// and, where a bani's length varies, the length, with a way on to every setting. Plain buttons and stable
/// bindings, so a choice never gets lost while the paath plays (rounds 1 and 2).
struct ReadingOptionsSheet: View {
    let library: LibraryData
    @Bindable var settings: AppSettings
    let options: ReadingOptions
    let theme: AppTheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.navigateTo) private var navigateTo
    /// Add a family voice was tapped: it opens once this panel has closed.
    @State private var addAfterClose = false

    private var translators: [(key: String, name: String)] {
        let present = ReaderLogic.translatorKeys(in: options.lines, language: settings.translationLanguage)
        return library.translatorOptions(settings.translationLanguage).filter { present.contains($0.key) }
    }

    /// The translator in use: the chosen one when this screen has it, else the first it has.
    private var translator: String? {
        let preferred = settings.preferredTranslators[settings.translationLanguage]
        return translators.contains { $0.key == preferred } ? preferred : translators.first?.key
    }

    var body: some View {
        NavigationStack {
            Form {
                if options.voices.count > 1 || options.onAddFamilyVoice != nil {
                    Section {
                        if options.voices.count > 1 {
                            ForEach(options.voices) { v in
                                checkRow(localizedName(v.name), checked: options.voiceId.map { $0 == v.id } ?? (v.name == options.voice)) { options.onChooseVoice(v.id) }
                            }
                        }
                        if options.onAddFamilyVoice != nil {
                            Button {
                                addAfterClose = true
                                dismiss()
                            } label: {
                                // The words in the text color: the accent on this gray row is about 3.3:1 in
                                // Sattva (the sweep, Dec 5). The plus keeps the accent.
                                HStack(spacing: 12) {
                                    Image(systemName: "plus").foregroundStyle(theme.accentColor)
                                    Text("Add a family voice").foregroundStyle(Color.primary)
                                }
                            }
                        }
                    } header: { header("Voice") }
                }
                Section {
                    Toggle("Roman letters", isOn: $settings.showRoman)
                    Toggle("Hindi letters", isOn: $settings.showHindi)
                    Toggle("Word meanings (Punjabi)", isOn: $settings.showWordMeanings)
                    Toggle("Pause marks", isOn: $settings.showVisraam)
                } header: { header("Under each line") }
                .tint(theme.accentColor)
                Section {
                    Picker("Translation", selection: $settings.translationLanguage) {
                        Text("English").tag("en")
                        Text("Hindi").tag("hi")
                        Text("Punjabi").tag("pu")
                        Text("None").tag("")
                    }
                    .pickerStyle(.segmented)
                    if translators.count > 1 {
                        ForEach(translators, id: \.key) { t in
                            checkRow(localizedName(t.name), checked: t.key == translator) {
                                settings.preferredTranslators[settings.translationLanguage] = t.key
                            }
                        }
                    }
                } header: { header("Translation") }
                Section {
                    HStack {
                        Button { settings.changeFontSize(by: -2) } label: { Label("Smaller", systemImage: "minus") }
                            .disabled(settings.fontSize <= AppSettings.fontSizeRange.lowerBound)
                        Spacer()
                        Button { settings.changeFontSize(by: 2) } label: { Label("Larger", systemImage: "plus") }
                            .disabled(settings.fontSize >= AppSettings.fontSizeRange.upperBound)
                    }
                    .buttonStyle(.borderless)
                } header: { header("Text size") }
                if options.showsLength {
                    Section {
                        TraditionLengthPicker(settings: settings, theme: theme)
                    } header: { header("Length") }
                }
                Section {
                    Button("All settings") {
                        dismiss()
                        navigateTo(.settings)
                    }
                }
            }
            .screenTitle("Options", theme: theme)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(theme.accentColor)
        .presentationDetents([.medium, .large])
        .onDisappear { if addAfterClose { options.onAddFamilyVoice?() } }
    }

    /// A section's heading. The system's gray is about 3.2:1 on this see-through panel in the light themes
    /// (the sweep, Dec 5); 70% of the text color is about 7:1 in light and dark.
    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title).foregroundStyle(Color.primary.opacity(0.7))
    }

    private func checkRow(_ title: String, checked: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(Color.primary)      // not the accent: these are choices (review finding 6)
                Spacer()
                if checked {
                    Image(systemName: "checkmark").foregroundStyle(theme.accentColor)
                }
            }
        }
        .accessibilityAddTraits(checked ? .isSelected : [])
    }
}
