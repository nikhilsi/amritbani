import SwiftUI

@main
struct AmritBaniApp: App {
    @State private var dataService = DataService()
    @State private var themeManager = ThemeManager()
    @State private var settings = AppSettings()
    @State private var playback = PlaybackService()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        GurmukhiFont.register()
    }

    var body: some Scene {
        WindowGroup {
            ContentView(dataService: dataService, themeManager: themeManager, settings: settings, playback: playback)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { playback.saveNow() }     // going to the background loses no place (spec 3.4)
        }
    }
}
