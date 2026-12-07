import SwiftUI

/// A row representing a track (thumbnail + title/artist + duration) with tap-to-play and download button.
struct TrackRowView: View {
    let track: Track
    var showDownloadButton = true
    @EnvironmentObject var player: PlayerManager
    @State private var isDownloaded = false
    @State private var isDownloading = false
    @State private var downloadProgress: Double = 0

    /// The shareable URL for this track (YouTube Music link), or nil for local files.
    private var shareURL: URL? {
        guard !track.videoId.hasPrefix("local-") else { return nil }
        return URL(string: "https://music.youtube.com/watch?v=\(track.videoId)")
    }

    var body: some View {
        HStack(spacing: 12) {
            // Tap area (thumbnail + text) — plays the track.
            Button { player.playTrack(track) } label: {
                HStack(spacing: 12) {
                    AsyncImageView(url: track.bestThumbnailURL, cornerRadius: 6)
                        .frame(width: 56, height: 56)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(track.title)
                            .font(.headline)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        if !track.artistNames.isEmpty {
                            Text(track.artistNames)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    Text(track.durationText)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }
            }
            .buttonStyle(.plain)

            // Share button (only for YouTube tracks with a link).
            if let url = shareURL {
                ShareLink(item: url, preview: SharePreview(track.title, image: Image(systemName: "music.note"))) {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            if showDownloadButton {
                downloadButton
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .task { await refreshDownloadState() }
    }

    @ViewBuilder
    private var downloadButton: some View {
        Button {
            Task { await toggleDownload() }
        } label: {
            if isDownloading {
                ProgressView(value: downloadProgress)
                    .scaleEffect(0.8)
            } else if isDownloaded {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
            } else {
                Image(systemName: "arrow.down.circle")
                    .foregroundColor(.accentColor)
            }
        }
        .buttonStyle(.plain)
        .disabled(isDownloading)
    }

    private func refreshDownloadState() async {
        isDownloaded = DownloadManager.shared.isDownloaded(videoId: track.videoId)
    }

    private func toggleDownload() async {
        if isDownloaded {
            try? DownloadManager.shared.delete(videoId: track.videoId)
            isDownloaded = false
        } else {
            isDownloading = true
            downloadProgress = 0
            do {
                _ = try await DownloadManager.shared.download(track: track) { p in
                    Task { @MainActor in self.downloadProgress = p }
                }
                isDownloaded = true
            } catch {
                // Silently fail; user can retry.
            }
            isDownloading = false
        }
    }
}
