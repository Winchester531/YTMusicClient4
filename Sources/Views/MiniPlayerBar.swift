import SwiftUI

/// Mini player bar shown above the tab bar when a track is loaded.
struct MiniPlayerBar: View {
    let track: Track
    var onOpen: () -> Void = {}
    @EnvironmentObject var player: PlayerManager

    var body: some View {
        HStack(spacing: 12) {
            // Tap area (artwork + text) — opens the full-screen player.
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    AsyncImageView(url: track.bestThumbnailURL, cornerRadius: 6)
                        .frame(width: 44, height: 44)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        if !track.artistNames.isEmpty {
                            Text(track.artistNames)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer()
                }
            }
            .buttonStyle(.plain)

            // Transport controls (separate buttons, not nested in the open-player button).
            Button { player.previous() } label: { Image(systemName: "backward.fill") }
                .buttonStyle(.plain)
                .foregroundColor(.primary)

            Button { player.togglePlayPause() } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.title2)
            }
            .buttonStyle(.plain)
            .foregroundColor(.primary)

            Button { player.next() } label: { Image(systemName: "forward.fill") }
                .buttonStyle(.plain)
                .foregroundColor(.primary)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(radius: 4)
        .padding(.horizontal, 16)
    }
}
