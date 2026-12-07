import SwiftUI

/// Going home from anywhere, and opening a screen from inside a sheet: ContentView sets both.
private struct GoHomeKey: EnvironmentKey { static let defaultValue: () -> Void = {} }
private struct NavigateKey: EnvironmentKey { static let defaultValue: (Route) -> Void = { _ in } }

extension EnvironmentValues {
    var goHome: () -> Void {
        get { self[GoHomeKey.self] }
        set { self[GoHomeKey.self] = newValue }
    }
    var navigateTo: (Route) -> Void {
        get { self[NavigateKey.self] }
        set { self[NavigateKey.self] = newValue }
    }
}

/// What the gear opens on a screen.
enum GearKind {
    /// The Settings screen.
    case settings
    /// This reading screen's options (the voice, letters, translation, text size).
    case options(() -> Void)
    /// No gear: on Settings itself.
    case none
}

/// The same toolbar on every screen (Nikhil, phone test round 4, as in GitaVani): at the top left a house
/// that goes home in one tap (not on Home itself), and at the top right a heart for Favorites, filled once
/// there are some, and the gear.
struct AppToolbar: ViewModifier {
    var home = true
    var heart = true
    var gear: GearKind = .settings
    @Environment(\.goHome) private var goHome
    @Environment(\.navigateTo) private var navigateTo
    @Environment(AppSettings.self) private var settings: AppSettings?

    func body(content: Content) -> some View {
        content.toolbar {
            if home {
                ToolbarItem(placement: .topBarLeading) {
                    Button { goHome() } label: { Image(systemName: "house") }
                        .accessibilityLabel("Home")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 16) {
                    // Buttons through navigateTo, which puts the keyboard away first (see ContentView.navigate).
                    if heart {
                        Button { navigateTo(.favorites) } label: {
                            Image(systemName: settings?.favoriteLines.isEmpty == false ? "heart.fill" : "heart")
                        }
                        .accessibilityLabel("Favorites")
                    }
                    switch gear {
                    case .settings:
                        Button { navigateTo(.settings) } label: { Image(systemName: "gearshape") }
                            .accessibilityLabel("Settings")
                    case .options(let open):
                        Button(action: open) { Image(systemName: "gearshape") }
                            .accessibilityLabel("Options")
                    case .none:
                        EmptyView()
                    }
                }
            }
        }
    }
}

extension View {
    func appToolbar(home: Bool = true, heart: Bool = true, gear: GearKind = .settings) -> some View {
        modifier(AppToolbar(home: home, heart: heart, gear: gear))
    }
}

extension View {
    /// A screen's title in the top bar, on up to two lines and shrinking to fit, instead of being cut off with "...". Between the back,
    /// home, heart and gear buttons there's about 125 points: Family voices in Punjabi and Hindi didn't fit (the
    /// sweep, Dec 5, #714), nor do names like Sri Guru Granth Sahib Ji. The navigation title stays set, for the
    /// back button and its menu. The text stops growing at the largest standard size, as the system's own does.
    func screenTitle(_ key: LocalizedStringKey, theme: AppTheme) -> some View {
        navigationTitle(key)
            .navigationBarTitleDisplayMode(.inline)
            .modifier(ScreenTitleBar(text: Text(key), theme: theme))
    }

    /// A title already in words (a bani's name, or text already translated), shown as it is. Disfavored, as
    /// SwiftUI's own is, so a plain "Settings" in code takes the translated version above.
    @_disfavoredOverload
    func screenTitle<S: StringProtocol>(_ title: S, theme: AppTheme) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .modifier(ScreenTitleBar(text: Text(title), theme: theme))
    }
}

/// Draws the title in the bar's middle. The system's title stays underneath, not drawn, for VoiceOver and the
/// back button (which reads the screen's name), so this one is hidden from VoiceOver: read both, it said the title
/// twice (second review, Dec 5). iOS 18's toolbar(removing: .title) took this one out of the bar too.
private struct ScreenTitleBar: ViewModifier {
    let text: Text
    let theme: AppTheme

    func body(content: Content) -> some View {
        content.toolbar { ToolbarItem(placement: .principal) { ScreenTitle(text: text, theme: theme) } }
    }
}

private struct ScreenTitle: View {
    let text: Text
    let theme: AppTheme

    var body: some View {
        // One line at the bar's usual size when it fits; else two smaller lines, which the bar's height holds.
        // Shrinking one line wasn't enough for long bani names ("Ramkali ki Var (Rai Balvand and Satta)").
        ViewThatFits(in: .horizontal) {
            text
                .font(.headline)
                .lineLimit(1)
            text
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                // The two lines stay at the standard size: grown with the text, long names were still cut off on
                // 375-point iPhones (SE, mini, Display Zoom) at XXL and up (review of 80384e9).
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
            .foregroundStyle(theme.primaryTextColor)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)
    }
}
