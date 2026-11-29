import SwiftUI

@main
struct AmritBaniApp: App {
    @State private var dataService = DataService()
    @State private var themeManager = ThemeManager()
    @State private var settings = AppSettings()

    init() {
        GurmukhiFont.register()
    }

    var body: some Scene {
        WindowGroup {
            ContentView(dataService: dataService, themeManager: themeManager, settings: settings)
        }
    }
}
