import Foundation
import Combine

/// A track the user listened to (for the "Listen again" history).
struct RecentPlay: Codable, Identifiable, Hashable {
    let videoId: String
    let title: String
    let artistNames: String
    let thumbnailURLString: String?
    let durationSeconds: Int?
    let playedAt: Date

    var id: String { videoId + "-" + String(playedAt.timeIntervalSince1970) }

    var thumbnailURL: URL? {
        guard let s = thumbnailURLString else { return nil }
        if s.hasPrefix("//") { return URL(string: "https:" + s) }
        return URL(string: s)
    }
}

/// Persists a rolling list of recently played tracks (local "Listen again" history).
@MainActor
final class RecentlyPlayedManager: ObservableObject {
    static let shared = RecentlyPlayedManager()

    private let maxItems = 30
    private let defaultsKey = "ytm.recentlyPlayed"

    @Published private(set) var tracks: [RecentPlay] = []

    private init() { load() }

    /// Record a track as just played (moves it to the top, deduplicates by videoId).
    func record(_ track: Track) {
        let now = Date()
        tracks.removeAll { $0.videoId == track.videoId }
        tracks.insert(RecentPlay(
            videoId: track.videoId,
            title: track.title,
            artistNames: track.artistNames,
            thumbnailURLString: track.bestThumbnailURL?.absoluteString,
            durationSeconds: track.durationSeconds,
            playedAt: now
        ), at: 0)
        if tracks.count > maxItems { tracks = Array(tracks.prefix(maxItems)) }
        save()
    }

    /// Remove a single entry.
    func remove(videoId: String) {
        tracks.removeAll { $0.videoId == videoId }
        save()
    }

    /// Clear the whole history.
    func clear() {
        tracks = []
        save()
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode([RecentPlay].self, from: data) {
            tracks = decoded.sorted { $0.playedAt > $1.playedAt }
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tracks) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}
