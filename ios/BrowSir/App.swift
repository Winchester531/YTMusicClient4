import SwiftUI

@main
struct BrowSirApp: App {
    @StateObject private var theme = ThemeManager()
    @StateObject private var downloads = DownloadManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(theme)
                .environmentObject(downloads)
                .preferredColorScheme(theme.scheme)
        }
    }
}
