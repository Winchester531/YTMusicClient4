import SwiftUI

/// Home tab вЂ” shows trending/featured content and quick-play suggestions.
struct HomeView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var auth: AuthManager
    @Environment(\.openAccount) private var openAccount
    @Environment(\.openSettings) private var openSettings
    @ObservedObject private var recent = RecentlyPlayedManager.shared
    @State private var featuredTracks: [Track] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    // A few curated search queries to surface content without auth.
    let seedQueries = ["lofi hip hop radio", "chill beats", "pop hits"]

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Home")
                        .font(.largeTitle)
                        .bold()
                        .padding(.horizontal, 16)
                        .padding(.top, 8)

                    // Quick access to Listen again (recently played).
                    if !recent.tracks.isEmpty {
                        NavigationLink(destination: RecentlyPlayedView()) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(LinearGradient(colors: [Color(red: 0.45, green: 0.55, blue: 0.95), Color(red: 0.25, green: 0.35, blue: 0.75)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 52, height: 52)
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(.title3)
                                        .foregroundColor(.white)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Listen again").font(.headline)
                                    Text("\(recent.tracks.count) recently played").font(.subheadline).foregroundColor(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundColor(.secondary)
                            }
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 16)
                    }

                    // Quick access to the Liked Songs album (signed in only).
                    if auth.isLoggedIn {
                        NavigationLink(destination: LikedSongsAlbumView()) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(LinearGradient(colors: [Color(red: 0.95, green: 0.35, blue: 0.45), Color(red: 0.75, green: 0.15, blue: 0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 52, height: 52)
                                    Image(systemName: "heart.fill")
                                        .font(.title3)
                                        .foregroundColor(.white)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Liked Songs")
                                        .font(.headline)
                                    Text("Your liked tracks on YouTube Music")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.secondary)
                            }
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 16)
                    }

                    if isLoading {
                        ProgressView()
                            .scaleEffect(1.5)
                            .frame(maxWidth: .infinity, minHeight: 200)
                    } else if let error = errorMessage {
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.largeTitle)
                                .foregroundColor(.secondary)
                            Text(error)
                                .multilineTextAlignment(.center)
                                .foregroundColor(.secondary)
                            Button("Retry") { Task { await loadFeatured() } }
                                .buttonStyle(.borderedProminent)
                        }
                        .padding(32)
                    } else if featuredTracks.isEmpty {
                        Text("No content found. Try searching for music.")
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        ForEach(featuredTracks) { track in
                            TrackRowView(track: track)
                        }
                    }
                }
                .padding(.bottom, 100)
            }
            .navigationTitle("YAYTM")
            .navigationBarItems(trailing: HStack(spacing: 16) {
                Button { openSettings.wrappedValue = true } label: {
                    Image(systemName: "gearshape")
                }
                Button { openAccount.wrappedValue = true } label: {
                    Image(systemName: "person.crop.circle")
                }
            })
        }
        .task { await loadFeatured(); await recent.refresh() }
    }

    private func loadFeatured() async {
        isLoading = true
        errorMessage = nil
        var allTracks: [Track] = []
        let api = YTMusicAPI.shared
        for query in seedQueries {
            do {
                let results = try await api.search(query: query, limit: 5)
                // Convert search results (songs/videos) into tracks we can play.
                for r in results where r.videoId != nil {
                    if let vid = r.videoId {
                        allTracks.append(Track(
                            videoId: vid,
                            title: r.title,
                            artists: [],
                            album: nil,
                            thumbnails: r.thumbnailURL.map { [Thumbnail(url: $0.absoluteString, width: 60, height: 60)] } ?? [],
                            durationSeconds: nil,
                            isExplicit: false
                        ))
                    }
                }
            } catch {
                // Continue with other queries even if one fails.
            }
        }
        // Deduplicate by videoId.
        var seen = Set<String>()
        featuredTracks = allTracks.filter { seen.insert($0.videoId).inserted }
        isLoading = false
        if featuredTracks.isEmpty && errorMessage == nil {
            errorMessage = "Could not load content. Check your connection and try again."
        }
    }
}


