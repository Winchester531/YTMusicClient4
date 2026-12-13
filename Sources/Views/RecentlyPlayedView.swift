import SwiftUI

/// "Listen again" history — recently played tracks, tappable to replay.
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
                        if !recent.tracks.isEmpty {
                            Button("Clear") { recent.clear() }
                                .font(.caption)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    if recent.tracks.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "clock.slash")
                                .font(.system(size: 44))
                                .foregroundColor(.secondary)
                            Text("Nothing listened yet")
                                .font(.headline)
                            Text("Play any track and it will appear here so you can listen again.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(32)
                    } else {
                        ForEach(recent.tracks) { play in
                            Button {
                                playRecent(play)
                            } label: {
                                HStack(spacing: 12) {
                                    AsyncImageView(url: play.thumbnailURL).frame(width: 52, height: 52)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(play.title)
                                            .font(.subheadline)
                                            .bold()
                                            .lineLimit(1)
                                        if !play.artistNames.isEmpty {
                                            Text(play.artistNames)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    Text(relativeTime(play.playedAt))
                                        .font(.caption2)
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
    }

    private func playRecent(_ play: RecentPlay) {
        let track = Track(
            videoId: play.videoId,
            title: play.title,
            artists: play.artistNames.isEmpty ? [] : [Artist(name: play.artistNames, id: nil)],
            album: nil,
            thumbnails: play.thumbnailURL.map { [Thumbnail(url: $0.absoluteString, width: 52, height: 52)] } ?? [],
            durationSeconds: play.durationSeconds,
            isExplicit: false
        )
        player.playTrack(track)
    }

    private func relativeTime(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "just now" }
        if interval < 3600 { return "\(Int(interval / 60))m ago" }
        if interval < 86400 { return "\(Int(interval / 3600))h ago" }
        return "\(Int(interval / 86400))d ago"
    }
}

