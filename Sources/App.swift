import SwiftUI

@main
struct YTMusicApp: App {
    @StateObject private var player = PlayerManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
        }
    }
}
