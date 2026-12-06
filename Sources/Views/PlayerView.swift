import SwiftUI

/// Full-screen now-playing view with artwork, progress slider and transport controls.
struct PlayerView: View {
    @EnvironmentObject var player: PlayerManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            // Background gradient from artwork (or dark fallback).
            LinearGradient(colors: [Color(red: 0.12, green: 0.10, blue: 0.18), Color(red: 0.05, green: 0.04, blue: 0.08)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                // Top bar with close button and "Now Playing" label.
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
                    // Placeholder for symmetry (download button lives below artwork).
                    Color.clear.frame(width: 32, height: 32)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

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
        }
        .ignoresSafeArea()
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds > 0 else { return "0:00" }
        let s = Int(seconds)
        let m = s / 60; let sec = s % 60
        return String(format: "%d:%02d", m, sec)
    }
}
