import SwiftUI

/// A row for a search result — plays songs/videos directly; shows albums/artists as info rows.
struct SearchResultRow: View {
    let result: SearchResult
    @EnvironmentObject var player: PlayerManager

    var body: some View {
        HStack(spacing: 12) {
            AsyncImageView(url: result.thumbnailURL, cornerRadius: 6)
                .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text(result.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                if let sub = result.subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                } else {
                    Text(kindLabel)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if result.videoId != nil {
                Image(systemName: "play.circle.fill")
                    .font(.title2)
                    .foregroundColor(.accentColor)
            } else {
                Image(systemName: kindIcon)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture { playResult() }
    }

    private var kindLabel: String {
        switch result.kind {
        case .song: return "Song"
        case .video: return "Video"
        case .album: return "Album"
        case .artist: return "Artist"
        case .playlist: return "Playlist"
        default: return "Result"
        }
    }

    private var kindIcon: String {
        switch result.kind {
        case .album: return "square.stack.3d.up"
        case .artist: return "person.crop.circle"
        case .playlist: return "list.bullet"
        default: return "music.note"
        }
    }

    private func playResult() {
        guard let vid = result.videoId else { return }
        // Build a minimal track from the search result and play it.
        let track = Track(
            videoId: vid,
            title: result.title,
            artists: [],
            album: nil,
            thumbnails: result.thumbnailURL.map { [Thumbnail(url: $0.absoluteString, width: 60, height: 60)] } ?? [],
            durationSeconds: nil,
            isExplicit: false
        )
        player.playTrack(track)
    }
}
