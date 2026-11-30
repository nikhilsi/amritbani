import Foundation

/// The language the app runs in (spec 3.1): what iOS picked from the app's own languages, English, Punjabi
/// or Hindi, by the phone's language or the per-app setting. Names follow it.
enum AppLanguage {
    static let code: String = Bundle.main.preferredLocalizations.first ?? "en"
    static var isPunjabi: Bool { code.hasPrefix("pa") }
    static var isHindi: Bool { code.hasPrefix("hi") }
}

/// A name from the data, such as a set, a Dasam Granth composition, a reciter or a translator, in the app's
/// language. The String Catalog holds each translation; a name it doesn't have stays in English.
func localizedName(_ english: String) -> String {
    String(localized: String.LocalizationValue(english))
}

extension BaniSummary {
    /// The bani's name in the app's language: BaniDB's Gurmukhi in Punjabi, its Hindi letters in Hindi, the
    /// English name otherwise.
    var name: String {
        if AppLanguage.isPunjabi, let g, !g.isEmpty { return ReaderLogic.displayGurmukhi(g) }
        if AppLanguage.isHindi, let h, !h.isEmpty { return h }
        return englishName
    }
}

extension Raag {
    /// The raag's name in the app's language: Gurmukhi in Punjabi, the English spelling otherwise.
    var name: String {
        if AppLanguage.isPunjabi, let g, !g.isEmpty { return ReaderLogic.displayGurmukhi(g) }
        return e.map(localizedName) ?? ""
    }
}

extension BaniSet {
    var displayName: String { localizedName(name) }
}

extension DasamComposition {
    var displayName: String { localizedName(name) }
}
