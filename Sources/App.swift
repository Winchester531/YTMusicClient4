import SwiftUI

@main
struct YAYTMApp: App {
    @StateObject private var player = PlayerManager.shared
    @StateObject private var auth = AuthManager.shared
    @StateObject private var settings = AppSettings.shared
    private let lockScreen = LockScreenManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
                .environmentObject(auth)
                .environmentObject(settings)
        }
    }
}
