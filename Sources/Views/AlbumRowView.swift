import SwiftUI

/// A row for an album in the user's library. Tapping plays the first matching track via search.
struct AlbumRowView: View {
    let album: LibraryAlbum
    @EnvironmentObject var player: PlayerManager
    @State private var isPlaying = false

    var body: some View {
        HStack(spacing: 12) {
            AsyncImageView(url: album.thumbnailURL, cornerRadius: 6)
                .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text(album.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                if let sub = album.subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button {
                Task { await playAlbum() }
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

    private func playAlbum() async {
        isPlaying = true
        defer { isPlaying = false }
        do {
            let results = try await YTMusicAPI.shared.search(query: album.title, limit: 5)
            if let first = results.first(where: { $0.videoId != nil }), let vid = first.videoId {
                let track = Track(
                    videoId: vid,
                    title: first.title,
                    artists: [],
                    album: Album(name: album.title, id: album.browseId),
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
