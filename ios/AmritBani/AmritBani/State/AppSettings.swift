import SwiftUI

/// Reading settings, saved in UserDefaults (spec 3.2, 3.6). Voices, speed and places arrive with the player (step 5).
@Observable
class AppSettings {
    var fontSize: Double {
        didSet { UserDefaults.standard.set(fontSize, forKey: "fontSize") }
    }

    /// Roman letters under each line.
    var showRoman: Bool {
        didSet { UserDefaults.standard.set(showRoman, forKey: "showRoman") }
    }

    /// Hindi (Devanagari) letters under each line.
    var showHindi: Bool {
        didSet { UserDefaults.standard.set(showHindi, forKey: "showHindi") }
    }

    /// Which translation shows under each line: "en", "hi", "pu", or "" for none.
    var translationLanguage: String {
        didSet { UserDefaults.standard.set(translationLanguage, forKey: "translationLanguage") }
    }

    /// The preferred translator in each language, by BaniDB key.
    var preferredTranslators: [String: String] {
        didSet { UserDefaults.standard.set(preferredTranslators, forKey: "preferredTranslators") }
    }

    /// Prof. Sahib Singh's Punjabi word meanings under each line, where BaniDB has them.
    var showWordMeanings: Bool {
        didSet { UserDefaults.standard.set(showWordMeanings, forKey: "showWordMeanings") }
    }

    /// Pause marks (visraam), shown lightly.
    var showVisraam: Bool {
        didSet { UserDefaults.standard.set(showVisraam, forKey: "showVisraam") }
    }

    /// While a recording plays, the word being recited lights up inside the lit line (#673). On by default.
    var highlightWords: Bool {
        didSet { UserDefaults.standard.set(highlightWords, forKey: "highlightWords") }
    }

    /// The tradition length for Rehras, Chaupai, Kirtan Sohila and Aarti (spec 3.6). SGPC by default.
    var traditionLength: TraditionLength {
        didSet { UserDefaults.standard.set(traditionLength.rawValue, forKey: "traditionLength") }
    }

    /// The voice chosen for each bani, by Khalis artist ID (spec 3.6). Keyed by bani ID as text.
    var preferredVoices: [String: Int] {
        didSet { UserDefaults.standard.set(preferredVoices, forKey: "preferredVoices") }
    }

    func voice(forBani id: Int) -> Int? { preferredVoices[String(id)] }

    /// Favorite lines by line ID, the newest first (spec 3.8).
    var favoriteLines: [Int] {
        didSet { UserDefaults.standard.set(favoriteLines, forKey: "favoriteLines") }
    }

    func isFavorite(_ line: Int) -> Bool { favoriteLines.contains(line) }

    func toggleFavorite(_ line: Int) {
        if let i = favoriteLines.firstIndex(of: line) {
            favoriteLines.remove(at: i)
        } else {
            favoriteLines.insert(line, at: 0)
        }
    }

    /// Dynamic Type scale factor, set from ContentView's @ScaledMetric. Not saved.
    var dynamicTypeScale: Double = 1.0

    /// Font size adjusted for the system Dynamic Type setting.
    var scaledFontSize: Double { fontSize * dynamicTypeScale }

    static let fontSizeRange: ClosedRange<Double> = 16...34

    func changeFontSize(by step: Double) {
        fontSize = min(max(fontSize + step, Self.fontSizeRange.lowerBound), Self.fontSizeRange.upperBound)
    }

    init() {
        let defaults = UserDefaults.standard
        let defaultFontSize: Double = UIDevice.current.userInterfaceIdiom == .pad ? 24.0 : 20.0
        fontSize = defaults.object(forKey: "fontSize") as? Double ?? defaultFontSize
        showRoman = defaults.object(forKey: "showRoman") as? Bool ?? AppLanguage.showsRomanByDefault
        showHindi = defaults.object(forKey: "showHindi") as? Bool ?? AppLanguage.isHindi
        translationLanguage = defaults.string(forKey: "translationLanguage") ?? AppLanguage.defaultTranslation
        preferredTranslators = defaults.dictionary(forKey: "preferredTranslators") as? [String: String] ?? [:]
        showVisraam = defaults.object(forKey: "showVisraam") as? Bool ?? true
        highlightWords = defaults.object(forKey: "highlightWords") as? Bool ?? true
        showWordMeanings = defaults.object(forKey: "showWordMeanings") as? Bool ?? false
        preferredVoices = defaults.dictionary(forKey: "preferredVoices") as? [String: Int] ?? [:]
        favoriteLines = defaults.array(forKey: "favoriteLines") as? [Int] ?? []
        traditionLength = TraditionLength(rawValue: defaults.string(forKey: "traditionLength") ?? "") ?? .sgpc
    }
}

/// BaniDB's four length flags for the banis whose length varies by tradition (spec 3.6, 4.3).
enum TraditionLength: String, CaseIterable, Identifiable {
    case sgpc, medium, taksal, buddhaDal

    var id: String { rawValue }

    /// The position of this length in a bani line's `len` flags.
    var flagIndex: Int {
        switch self {
        case .sgpc: 0
        case .medium: 1
        case .taksal: 2
        case .buddhaDal: 3
        }
    }

    var label: String {
        switch self {
        case .sgpc: String(localized: "SGPC")
        case .medium: String(localized: "Medium")
        case .taksal: String(localized: "Taksal")
        case .buddhaDal: String(localized: "Buddha Dal")
        }
    }

    var detail: String {
        switch self {
        case .sgpc: String(localized: "The Akal Takht (SGPC) standard.")
        case .medium: String(localized: "Often read by the Akhand Kirtani Jatha and others.")
        case .taksal: String(localized: "Often read by Damdami Taksal and others.")
        case .buddhaDal: String(localized: "Longest. Most common in the Buddha Dal.")
        }
    }
}
