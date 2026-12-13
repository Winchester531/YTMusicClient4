import SwiftUI

/// A row for a downloaded track — plays the local file and shows delete button.
struct DownloadedTrackRow: View {
    let entry: DownloadedTrack
    @EnvironmentObject var player: PlayerManager

    var body: some View {
        HStack(spacing: 12) {
            AsyncImageView(url: entry.thumbnailURL, cornerRadius: 6)
                .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                if !entry.artistNames.isEmpty {
                    Text(entry.artistNames)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if let secs = entry.durationSeconds {
                Text(formatDuration(secs))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture { playDownloaded() }
    }

    private func formatDuration(_ s: Int) -> String {
        let m = s / 60; let sec = s % 60
        return String(format: "%d:%02d", m, sec)
    }

    private func playDownloaded() {
        // Reconstruct a Track from the downloaded entry so the player can use it.
        let track = Track(
            videoId: entry.videoId,
            title: entry.title,
            artists: [],
            album: nil,
            thumbnails: entry.thumbnailURLString.map { [Thumbnail(url: $0, width: 60, height: 60)] } ?? [],
            durationSeconds: entry.durationSeconds,
            isExplicit: false
        )
        player.playTrack(track)
    }
}
