import SwiftUI

/// A row for an artist in the user's library. Tapping plays a track by that artist via search.
struct ArtistRowView: View {
    let artist: LibraryArtist
    @EnvironmentObject var player: PlayerManager
    @State private var isPlaying = false

    var body: some View {
        HStack(spacing: 12) {
            AsyncImageView(url: artist.thumbnailURL, cornerRadius: 28)
                .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text(artist.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                if let sub = artist.subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button {
                Task { await playArtist() }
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

    private func playArtist() async {
        isPlaying = true
        defer { isPlaying = false }
        do {
            let results = try await YTMusicAPI.shared.search(query: artist.title, limit: 5)
            if let first = results.first(where: { $0.videoId != nil }), let vid = first.videoId {
                let track = Track(
                    videoId: vid,
                    title: first.title,
                    artists: [Artist(name: artist.title, id: artist.browseId)],
                    album: nil,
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