import SwiftUI

/// Home tab — shows trending/featured content and quick-play suggestions.
struct HomeView: View {
    @EnvironmentObject var player: PlayerManager
    @Environment(\.openAccount) private var openAccount
    @Environment(\.openSettings) private var openSettings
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
            .navigationTitle("YouTube Music")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { openSettings.wrappedValue = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { openAccount.wrappedValue = true } label: {
                        Image(systemName: "person.crop.circle")
                    }
                }
            }
        }
        .task { await loadFeatured() }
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
