import SwiftUI

@main
struct YTMusicApp: App {
    @StateObject private var player = PlayerManager.shared
    @StateObject private var auth = AuthManager.shared
    @StateObject private var settings = AppSettings.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
                .environmentObject(auth)
                .environmentObject(settings)
        }
    }
}
