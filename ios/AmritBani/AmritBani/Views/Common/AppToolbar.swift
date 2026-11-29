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
                    if heart {
                        NavigationLink(value: Route.favorites) {
                            Image(systemName: settings?.favoriteLines.isEmpty == false ? "heart.fill" : "heart")
                        }
                        .accessibilityLabel("Favorites")
                    }
                    switch gear {
                    case .settings:
                        NavigationLink(value: Route.settings) { Image(systemName: "gearshape") }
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
