import SwiftUI

/// Root view with a tab bar (Home / Search / Library) and an overlay player bar.
struct ContentView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var auth: AuthManager
    @State private var selectedTab = 0
    @State private var showPlayer = false
    @State private var showAccount = false

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                HomeView()
                    .tabItem { Label("Home", systemImage: "house.fill") }
                    .tag(0)

                SearchView()
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }
                    .tag(1)

                LibraryView()
                    .tabItem { Label("Library", systemImage: "music.note.list") }
                    .tag(2)
            }

            // Mini player bar at the bottom (above tab bar) when a track is loaded.
            if let track = player.currentTrack {
                MiniPlayerBar(track: track, onOpen: { showPlayer = true })
                    .padding(.bottom, 60)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut, value: player.currentTrack?.videoId)
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView()
                .environmentObject(player)
        }
        .sheet(isPresented: $showAccount) {
            AccountView()
                .environmentObject(auth)
        }
        // Expose the account sheet trigger to child views via a simple environment value.
        .environment(\.openAccount, Binding<Bool>(get: { showAccount }, set: { showAccount = $0 }))
    }
}

// MARK: - Environment key for opening the account sheet from any view

private struct OpenAccountKey: EnvironmentKey {
    static let defaultValue = Binding<Bool>(get: { false }, set: { _ in })
}

extension EnvironmentValues {
    var openAccount: Binding<Bool> {
        get { self[OpenAccountKey.self] }
        set { self[OpenAccountKey.self] = newValue }
    }
}
