import SwiftUI

/// "Listen again" — tracks from the server-side history (music.youtube.com/listen_again).
struct RecentlyPlayedView: View {
    @EnvironmentObject var player: PlayerManager
    @StateObject private var recent = RecentlyPlayedManager.shared

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .foregroundColor(.accentColor)
                        Text("Listen again")
                            .font(.title2)
                            .bold()
                        Spacer()
                        Button("Refresh") { Task { await recent.refresh() } }
                            .font(.caption)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    if recent.isLoading && recent.tracks.isEmpty {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                    } else if let error = recent.errorMessage, recent.tracks.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.largeTitle)
                                .foregroundColor(.secondary)
                            Text(error)
                                .multilineTextAlignment(.center)
                                .foregroundColor(.secondary)
                            Button("Retry") { Task { await recent.refresh() } }
                                .buttonStyle(.borderedProminent)
                        }
                        .padding(32)
                    } else if recent.tracks.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "clock.slash")
                                .font(.system(size: 44))
                                .foregroundColor(.secondary)
                            Text("No history yet")
                                .font(.headline)
                            Text("Tracks you listen to on YouTube Music will appear here.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(32)
                    } else {
                        ForEach(recent.tracks) { track in
                            Button {
                                player.playTrack(track)
                            } label: {
                                HStack(spacing: 12) {
                                    AsyncImageView(url: track.bestThumbnailURL).frame(width: 52, height: 52)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(track.title)
                                            .font(.subheadline)
                                            .bold()
                                            .lineLimit(1)
                                        if !track.artistNames.isEmpty {
                                            Text(track.artistNames)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "play.circle")
                                        .foregroundColor(.secondary)
                                }
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.bottom, 100)
            }
            .navigationTitle("Listen again")
        }
        .task { await recent.refresh() }
    }
}
