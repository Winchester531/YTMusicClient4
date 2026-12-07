import SwiftUI

/// Full-screen now-playing view with artwork, progress slider and transport controls.
struct PlayerView: View {
    @EnvironmentObject var player: PlayerManager
    @Environment(\.dismiss) private var dismiss

    // Swipe-down gesture state (drag offset + whether we're actively dragging).
    @State private var dragOffset: CGFloat = 0

    /// The shareable URL for the current track, or nil for local files / no track.
    private var shareURL: URL? {
        guard let track = player.currentTrack else { return nil }
        guard !track.videoId.hasPrefix("local-") else { return nil }
        return URL(string: "https://music.youtube.com/watch?v=\(track.videoId)")
    }

    /// Drag gesture applied to the top drag region (grabber + header) — swipe down past threshold → dismiss.
    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                let dy = max(0, value.translation.height)
                dragOffset = dy
            }
            .onEnded { value in
                if value.translation.height > 120 {
                    dismiss()
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        dragOffset = 0
                    }
                }
            }
    }

    var body: some View {
        ZStack {
            // Background gradient from artwork (or dark fallback).
            LinearGradient(colors: [Color(red: 0.12, green: 0.10, blue: 0.18), Color(red: 0.05, green: 0.04, blue: 0.08)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                // Drag region (grabber + header) — swipe down to dismiss.
                VStack(spacing: 8) {
                    Capsule()
                        .fill(Color.white.opacity(0.4))
                        .frame(width: 40, height: 5)
                        .padding(.top, 6)

                    // Top bar with close button and "Now Playing" label + share.
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.down")
                                .font(.title2)
                                .foregroundColor(.white)
                        }
                        Spacer()
                        Text("NOW PLAYING")
                            .font(.caption)
                            .bold()
                            .tracking(2)
                            .foregroundColor(.white.opacity(0.7))
                        Spacer()
                        if let url = shareURL, let track = player.currentTrack {
                            ShareLink(item: url, preview: SharePreview(track.title, image: Image(systemName: "music.note"))) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.title2)
                                    .foregroundColor(.white)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Color.clear.frame(width: 32, height: 32)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                // Only the header initiates the drag; the whole VStack translates via shared offset.
                .gesture(dragGesture)

                // Artwork
                if let track = player.currentTrack {
                    AsyncImageView(url: track.bestThumbnailURL, cornerRadius: 16)
                        .frame(maxWidth: 320, maxHeight: 320)
                        .shadow(radius: 20)
                } else {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.gray.opacity(0.2))
                        .frame(maxWidth: 320, maxHeight: 320)
                }

                // Track info
                if let track = player.currentTrack {
                    VStack(spacing: 6) {
                        Text(track.title)
                            .font(.title2)
                            .bold()
                            .foregroundColor(.white)
                            .lineLimit(1)
                        if !track.artistNames.isEmpty {
                            Text(track.artistNames)
                                .font(.headline)
                                .foregroundColor(.white.opacity(0.7))
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Progress slider + times
                VStack(spacing: 6) {
                    Slider(value: Binding(get: { player.progress }, set: { player.seek(to: $0) }), in: 0...1)
                        .tint(.white)
                    HStack {
                        Text(formatTime(player.progress * player.duration))
                        Spacer()
                        Text(formatTime(player.duration))
                    }
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))
                    .monospacedDigit()
                }
                .padding(.horizontal, 32)

                // Transport controls
                HStack(spacing: 40) {
                    Button { player.previous() } label: {
                        Image(systemName: "backward.fill")
                            .font(.title2)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.white)

                    Button { player.togglePlayPause() } label: {
                        Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 64))
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.white)

                    Button { player.next() } label: {
                        Image(systemName: "forward.fill")
                            .font(.title2)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.white)
                }

                // Error message (if any)
                if let err = player.errorMessage {
                    Text(err)
                        .font(.caption)
                        .foregroundColor(.yellow)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                Spacer()
            }
            // Translate the whole content down as you drag (gesture lives on the header region).
            .offset(y: dragOffset)
        }
        .ignoresSafeArea()
        // Reset the drag offset whenever a new track starts.
        .onChange(of: player.currentTrack?.videoId) { _ in
            dragOffset = 0
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds > 0 else { return "0:00" }
        let s = Int(seconds)
        let m = s / 60; let sec = s % 60
        return String(format: "%d:%02d", m, sec)
    }
}
