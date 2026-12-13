import Foundation
import Combine

/// Server-backed "Listen again" history (music.youtube.com/listen_again).
/// Tracks are fetched from the YouTube Music API, not from local storage.
@MainActor
final class RecentlyPlayedManager: ObservableObject {
    static let shared = RecentlyPlayedManager()

    @Published private(set) var tracks: [Track] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private init() {}

    /// Fetch the server-side listen-again history.
    func refresh() async {
        isLoading = true
        errorMessage = nil
        do {
            tracks = try await YTMusicAPI.shared.getListenAgain(limit: 30)
        } catch {
            tracks = []
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
