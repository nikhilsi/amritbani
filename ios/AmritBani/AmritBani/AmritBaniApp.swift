import SwiftUI

@main
struct AmritBaniApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var dataService = DataService()
    @State private var themeManager = ThemeManager()
    @State private var settings = AppSettings()
    @State private var downloads: DownloadStore
    @State private var playback: PlaybackService
    @State private var hukamnama = HukamnamaService()
    /// Find by listening (#689): the kirtan model on the phone, and the listener that uses it.
    @State private var kirtanModel = KirtanModelStore()
    @State private var kirtanListener = KirtanListener()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        GurmukhiFont.register()
        let store = DownloadStore()
        _downloads = State(initialValue: store)
        _playback = State(initialValue: PlaybackService(downloads: store))
    }

    var body: some Scene {
        WindowGroup {
            ContentView(dataService: dataService, themeManager: themeManager, settings: settings, playback: playback,
                        hukamnama: hukamnama)
                .environment(kirtanModel)
                .environment(kirtanListener)
                .task {
                    if let files = await dataService.listedAudioFiles() { downloads.removeUnlisted(keeping: files) }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { playback.saveNow() }     // going to the background loses no place (spec 3.4)
            // Back in front, maybe a day later: today's Hukamnama (step 9 review, finding 5).
            if phase == .active { Task { await hukamnama.refresh() } }
        }
    }
}

/// iOS wakes the app when background downloads finish while it's closed (spec 3.6): keep the completion
/// until the session has reported every file. Two sessions: the recordings', and Find by listening's model.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        if identifier == KirtanModelStore.sessionIdentifier {
            if ModelDownloads.eventsFinishedEarly {
                ModelDownloads.eventsFinishedEarly = false
                completionHandler()
            } else {
                ModelDownloads.finishEvents = completionHandler
            }
            return
        }
        if BackgroundDownloads.eventsFinishedEarly {
            BackgroundDownloads.eventsFinishedEarly = false
            completionHandler()
        } else {
            BackgroundDownloads.finishEvents = completionHandler
        }
    }
}
