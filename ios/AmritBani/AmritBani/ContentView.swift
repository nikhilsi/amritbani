import SwiftUI

/// Where a tap in the app leads.
enum Route: Hashable {
    case settings, help, about, characterCheck
    case set(String)
    case bani(Int)
    case allBanis
    case raag(Int)
    case dasam
}

struct ContentView: View {
    let dataService: DataService
    let themeManager: ThemeManager
    let settings: AppSettings

    @State private var navigationPath = NavigationPath()
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @State private var showOnboarding = false
    @ScaledMetric(relativeTo: .body) private var dynamicTypeBase: CGFloat = 16

    var theme: AppTheme { themeManager.currentTheme }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                if let library = dataService.library {
                    LibraryView(library: library, dataService: dataService, themeManager: themeManager, settings: settings)
                } else if let error = dataService.loadError {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 48))
                            .foregroundStyle(theme.secondaryTextColor)
                        Text("Unable to load")
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundStyle(theme.primaryTextColor)
                        Text(error)
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryTextColor)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                } else {
                    ProgressView("Loading…")
                }
            }
            .navigationDestination(for: Route.self) { route in
                destination(route)
            }
        }
        .tint(theme.accentColor)
        .preferredColorScheme(themeManager.isDarkTheme ? .dark : .light)
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView {
                hasSeenOnboarding = true
                showOnboarding = false
            }
        }
        .onAppear {
            if !hasSeenOnboarding {
                showOnboarding = true
            }
            settings.dynamicTypeScale = dynamicTypeBase / 16.0
        }
        .onChange(of: dynamicTypeBase) { _, newValue in
            settings.dynamicTypeScale = newValue / 16.0
        }
        #if DEBUG
        .onChange(of: dataService.isLoaded) { _, loaded in
            // Test aid for debug builds: launch with "-ABOpen character-check" to open the font check.
            let args = ProcessInfo.processInfo.arguments
            if loaded, let i = args.firstIndex(of: "-ABOpen"), i + 1 < args.count, args[i + 1] == "character-check" {
                navigationPath.append(Route.characterCheck)
            }
        }
        #endif
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .settings:
            SettingsView(themeManager: themeManager, settings: settings)
        case .help:
            HelpView(theme: theme)
        case .about:
            AboutView(theme: theme, version: dataService.version)
        case .characterCheck:
            CharacterCheckView(dataService: dataService, theme: theme)
        case .set(let key):
            ComingSoonView(theme: theme, title: dataService.library?.sets.first { $0.key == key }?.name ?? "Set",
                           note: "The set screen arrives in step 3, the reader.")
        case .bani(let id):
            ComingSoonView(theme: theme, title: dataService.baniSummary(id: id)?.r?.capitalized ?? "Bani",
                           note: "The bani screen arrives in step 3, the reader.")
        case .allBanis:
            BaniListView(library: dataService.library, theme: theme)
        case .raag(let id):
            ComingSoonView(theme: theme, title: dataService.library?.raags.first { $0.raagID == id }?.english ?? "Raag",
                           note: "Reading by ang arrives in step 3, the reader.")
        case .dasam:
            ComingSoonView(theme: theme, title: "Dasam Granth",
                           note: "Browsing by composition and page arrives in step 3, the reader.")
        }
    }
}
