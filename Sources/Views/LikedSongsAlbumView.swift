import SwiftUI

/// Album view for the user's Liked Songs on YouTube Music.
/// Shows a header (artwork + track count + play-all) and the full list of liked tracks.
struct LikedSongsAlbumView: View {
    @EnvironmentObject var player: PlayerManager

    @State private var tracks: [Track] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Album header card.
                    HStack(spacing: 16) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(LinearGradient(colors: [Color(red: 0.95, green: 0.35, blue: 0.45), Color(red: 0.75, green: 0.15, blue: 0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 96, height: 96)
                            Image(systemName: "heart.fill")
                                .font(.system(size: 44, weight: .bold))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Liked Songs")
                                .font(.title2)
                                .bold()
                            if isLoading {
                                ProgressView().scaleEffect(0.8)
                            } else {
                                Text("\(tracks.count) track\(tracks.count == 1 ? "" : "s") • Liked on YouTube Music")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color(.systemGray6)))
                    .padding(.horizontal, 16)

                    // Play-all button.
                    Button {
                        playAll()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "play.fill")
                            Text("Play all")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(tracks.isEmpty || isLoading)
                    .padding(.horizontal, 16)

                    // Track list / states.
                    if isLoading {
                        ProgressView().scaleEffect(1.5).frame(maxWidth: .infinity, minHeight: 120)
                    } else if let error = errorMessage {
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.largeTitle)
                                .foregroundColor(.secondary)
                            Text(error)
                                .multilineTextAlignment(.center)
                                .foregroundColor(.secondary)
                            Button("Retry") { Task { await load() } }
                                .buttonStyle(.borderedProminent)
                        }
                        .padding(32)
                    } else if tracks.isEmpty {
                        Text("No liked songs yet. Like tracks on YouTube Music to see them here.")
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(32)
                    } else {
                        ForEach(tracks) { track in TrackRowView(track: track) }
                    }
                }
                .padding(.bottom, 100)
            }
            .navigationTitle("Liked Songs")
        }
        .task { await load() }
    }

    // MARK: - Data loading

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            tracks = try await YTMusicAPI.shared.getLikedSongs(limit: 100)
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "Could not load liked songs. Check your connection and sign in again if needed."
        }
        isLoading = false
    }

    private func playAll() {
        guard !tracks.isEmpty else { return }
        player.setQueue(tracks, startAt: 0)
    }
}
