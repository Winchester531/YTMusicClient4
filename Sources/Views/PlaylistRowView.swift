import SwiftUI

/// A row for a playlist in the user's library. Tapping plays the first matching track via search.
struct PlaylistRowView: View {
    let playlist: LibraryPlaylist
    @EnvironmentObject var player: PlayerManager
    @State private var isPlaying = false

    var body: some View {
        HStack(spacing: 12) {
            AsyncImageView(url: playlist.thumbnailURL, cornerRadius: 6)
                .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text(playlist.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                if let sub = playlist.subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                } else if let count = playlist.trackCount {
                    Text("\(count) tracks")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button {
                Task { await playPlaylist() }
            } label: {
                if isPlaying {
                    ProgressView().scaleEffect(0.8)
                } else {
                    Image(systemName: "play.circle.fill")
                        .font(.title2)
                        .foregroundColor(.accentColor)
                }
            }
            .buttonStyle(.plain)
            .disabled(isPlaying)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func playPlaylist() async {
        isPlaying = true
        defer { isPlaying = false }
        do {
            let results = try await YTMusicAPI.shared.search(query: playlist.title, limit: 5)
            if let first = results.first(where: { $0.videoId != nil }), let vid = first.videoId {
                let track = Track(
                    videoId: vid,
                    title: first.title,
                    artists: [],
                    album: Album(name: playlist.title, id: playlist.playlistId),
                    thumbnails: first.thumbnailURL.map { [Thumbnail(url: $0.absoluteString, width: 60, height: 60)] } ?? [],
                    durationSeconds: nil,
                    isExplicit: false
                )
                player.playTrack(track)
            }
        } catch {
            // Non-fatal — user can retry or search manually.
        }
    }
}