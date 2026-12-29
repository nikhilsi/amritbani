import SwiftUI

/// GitaVani's four themes, plus a highlight and a margin bar for the line being recited (spec 3.2).
/// Contrast is checked by scripts/check_theme_contrast.py (text at least 4.5:1, the bar at least 3:1
/// against the highlight). The accent colors text and icons too, so it passes 4.5:1 on the page and on
/// cards: Apple's accessibility audit found it below that in Sattva, Parchment and Lotus (#714, Dec 5).
struct AppTheme {
    let name: String
    let displayName: String
    let backgroundColor: Color
    let primaryTextColor: Color
    let secondaryTextColor: Color
    let accentColor: Color
    let cardBackgroundColor: Color
    /// Behind the line being recited.
    let highlightColor: Color
    /// The bar in the margin of the line being recited, so the highlight never relies on color alone.
    let highlightBarColor: Color
    /// Learn's Slipped mark and its word: readable on the page and on cards, and well apart from the accent, which
    /// marks Right. The system orange was about 2:1 on the light themes (found Dec 28, 2026).
    let slippedColor: Color
}

extension AppTheme {
    static let sattva = AppTheme(
        name: "sattva",
        displayName: String(localized: "Sattva"),
        backgroundColor: Color(red: 1.0, green: 1.0, blue: 1.0),
        primaryTextColor: Color(red: 0.102, green: 0.102, blue: 0.102),
        secondaryTextColor: Color(red: 0.4, green: 0.4, blue: 0.4),
        accentColor: Color(red: 0.0, green: 0.484, blue: 0.484),
        cardBackgroundColor: Color(red: 0.96, green: 0.96, blue: 0.96),
        highlightColor: Color(red: 0.851, green: 0.941, blue: 0.937),
        highlightBarColor: Color(red: 0.0, green: 0.502, blue: 0.502),
        slippedColor: Color(red: 0.7, green: 0.29, blue: 0.0)
    )

    static let parchment = AppTheme(
        name: "parchment",
        displayName: String(localized: "Parchment"),
        backgroundColor: Color(red: 0.961, green: 0.941, blue: 0.91),
        primaryTextColor: Color(red: 0.243, green: 0.173, blue: 0.11),
        secondaryTextColor: Color(red: 0.468, green: 0.388, blue: 0.316),
        accentColor: Color(red: 0.572, green: 0.356, blue: 0.068),
        cardBackgroundColor: Color(red: 0.929, green: 0.906, blue: 0.867),
        highlightColor: Color(red: 0.965, green: 0.875, blue: 0.718),
        highlightBarColor: Color(red: 0.62, green: 0.37, blue: 0.05),
        slippedColor: Color(red: 0.73, green: 0.07, blue: 0.17)
    )

    static let dusk = AppTheme(
        name: "dusk",
        displayName: String(localized: "Dusk"),
        backgroundColor: Color(red: 0.11, green: 0.11, blue: 0.18),
        primaryTextColor: Color(red: 0.91, green: 0.894, blue: 0.863),
        secondaryTextColor: Color(red: 0.659, green: 0.596, blue: 0.502),
        accentColor: Color(red: 0.831, green: 0.659, blue: 0.263),
        cardBackgroundColor: Color(red: 0.157, green: 0.157, blue: 0.231),
        highlightColor: Color(red: 0.227, green: 0.2, blue: 0.314),
        highlightBarColor: Color(red: 0.831, green: 0.659, blue: 0.263),
        slippedColor: Color(red: 1.0, green: 0.56, blue: 0.5)
    )

    static let lotus = AppTheme(
        name: "lotus",
        displayName: String(localized: "Lotus"),
        backgroundColor: Color(red: 1.0, green: 0.961, blue: 0.902),
        primaryTextColor: Color(red: 0.29, green: 0.11, blue: 0.11),
        secondaryTextColor: Color(red: 0.47, green: 0.37, blue: 0.27),
        accentColor: Color(red: 0.722, green: 0.277, blue: 0.0),
        cardBackgroundColor: Color(red: 0.976, green: 0.929, blue: 0.863),
        highlightColor: Color(red: 0.988, green: 0.851, blue: 0.69),
        highlightBarColor: Color(red: 0.74, green: 0.27, blue: 0.0),
        slippedColor: Color(red: 0.7, green: 0.03, blue: 0.24)
    )

    static let all: [AppTheme] = [.sattva, .parchment, .dusk, .lotus]

    static func named(_ name: String) -> AppTheme {
        all.first { $0.name == name } ?? .parchment
    }
}

extension AppTheme {
    /// Text drawn on the accent color: black or white, whichever has more contrast with it (breaker finding 9).
    /// Since the accents were deepened on Dec 5 (#714) it's white in Sattva, Parchment and Lotus, black in
    /// Dusk.
    var onAccentColor: Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(accentColor).getRed(&r, green: &g, blue: &b, alpha: &a)
        func lin(_ c: CGFloat) -> CGFloat { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let luminance = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        return luminance > 0.179 ? .black : .white
    }
}
