import SwiftUI

/// Library tab - shows the user's YouTube Music library (liked songs, playlists, artists + albums) and downloaded tracks.
struct LibraryView: View {
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var settings: AppSettings
    @Environment(\.openAccount) private var openAccount
    @Environment(\.openSettings) private var openSettings
    
    @ObservedObject private var recent = RecentlyPlayedManager.shared

    @State private var downloads: [DownloadedTrack] = []
    @State private var likedSongs: [Track] = []
    @State private var albums: [LibraryAlbum] = []
    @State private var playlists: [LibraryPlaylist] = []
    @State private var artists: [LibraryArtist] = []
    @State private var localTracks: [Track] = []
    @State private var isLoadingDownloads = true
    @State private var isLoadingLibrary = false
    @State private var libraryError: String?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Listen again section (recently played).
                    if !recent.tracks.isEmpty {
                        NavigationLink(destination: RecentlyPlayedView()) {
                            HStack(spacing: 8) {
                                Image(systemName: "clock.arrow.circlepath").foregroundColor(.accentColor)
                                Text("Listen again (\(recent.tracks.count))").font(.headline)
                                Spacer()
                                Image(systemName: "chevron.right").foregroundColor(.secondary)
                            }
                            .padding(.horizontal, 16)
                        }
                        .buttonStyle(.plain)
                    }

                    // Account status banner (if not signed in).
                    if !auth.isLoggedIn {
                        Button { openAccount.wrappedValue = true } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "person.crop.circle")
                                    .font(.title2)
                                    .foregroundColor(.accentColor)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Sign in to see your library")
                                        .font(.headline)
                                    Text("Liked songs, playlists, artists and albums from YouTube Music appear here after sign-in.")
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
                    } else {
                        // Library sections (requires sign-in).
                        if isLoadingLibrary {
                            ProgressView().scaleEffect(1.5).frame(maxWidth: .infinity, minHeight: 120)
                        } else if let error = libraryError {
                            VStack(spacing: 8) {
                                Text(error).foregroundColor(.secondary).multilineTextAlignment(.center)
                                Button("Retry") { Task { await loadLibrary() } }
                                    .buttonStyle(.borderedProminent)
                            }
                            .padding(24)
                        } else {
                            if !likedSongs.isEmpty {
                                NavigationLink(destination: LikedSongsAlbumView()) {
                                    HStack(spacing: 8) {
                                        Image(systemName: "heart.fill").foregroundColor(.accentColor)
                                        Text("Liked Songs (\(likedSongs.count))").font(.headline)
                                        Spacer()
                                        Image(systemName: "chevron.right").foregroundColor(.secondary)
                                    }
                                    .padding(.horizontal, 16)
                                }
                                .buttonStyle(.plain)
                                ForEach(likedSongs) { track in TrackRowView(track: track) }
                            }
                            if !playlists.isEmpty {
                                librarySectionHeader(title: "Playlists (\(playlists.count))", icon: "music.note.list")
                                ForEach(playlists) { playlist in PlaylistRowView(playlist: playlist) }
                            }
                            if !artists.isEmpty {
                                librarySectionHeader(title: "Artists (\(artists.count))", icon: "person.2.fill")
                                ForEach(artists) { artist in ArtistRowView(artist: artist) }
                            }
                            if !albums.isEmpty {
                                librarySectionHeader(title: "Albums (\(albums.count))", icon: "square.stack.fill")
                                ForEach(albums) { album in AlbumRowView(album: album) }
                            }
                            if likedSongs.isEmpty && playlists.isEmpty && artists.isEmpty && albums.isEmpty {
                                Text("Your library is empty. Add songs, playlists, artists and albums on YouTube Music to see them here.")
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                                    .padding(24)
                            }
                        }
                    }
                    // Downloaded tracks section (always available, offline playback).
                    librarySectionHeader(title: "Downloaded (\(downloads.count))", icon: "arrow.down.circle")
                    if isLoadingDownloads {
                        ProgressView().scaleEffect(1.2).frame(maxWidth: .infinity, minHeight: 60)
                    } else if downloads.isEmpty {
                        Text("No downloads yet. Tap the download button on any track to save it for offline listening.")
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(24)
                    } else {
                        ForEach(downloads) { entry in DownloadedTrackRow(entry: entry) }
                            .onDelete(perform: deleteEntries)
                    }

                    // Local files section (tracks from user-selected folders).
                    if !localTracks.isEmpty {
                        librarySectionHeader(title: "Local Files (\(localTracks.count))", icon: "folder.fill")
                        ForEach(localTracks) { track in TrackRowView(track: track, showDownloadButton: false) }
                    } else if !settings.localFoldersBookmarks.isEmpty {
                        librarySectionHeader(title: "Local Files (0)", icon: "folder.fill")
                        Text("No audio files found in the selected folders.")
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(24)
                    }
                }
                .padding(.bottom, 100)
            }
            .navigationTitle("Library")
            .navigationBarItems(trailing: Button { openSettings.wrappedValue = true } label: {
                Image(systemName: "gearshape")
            })
        }
        .task { await refresh(); await recent.refresh() }
        .onChange(of: auth.isLoggedIn) { _ in Task { await loadLibrary() } }
        .onChange(of: settings.localFoldersBookmarks) { _ in Task { await scanLocalFiles() } }
    }

    // MARK: - Section header helper

    private func librarySectionHeader(title: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundColor(.accentColor)
            Text(title).font(.headline)
            Spacer()
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Data loading

    private func refresh() async {
        isLoadingDownloads = true
        downloads = DownloadManager.shared.loadLibrary()
            .sorted { $0.downloadedAt > $1.downloadedAt }
        isLoadingDownloads = false
        await loadLibrary()
        await scanLocalFiles()
    }

    private func scanLocalFiles() async {
        localTracks = await LocalLibraryScanner.shared.scan()
    }

    private func loadLibrary() async {
        guard auth.isLoggedIn else { return }
        isLoadingLibrary = true
        libraryError = nil
        let api = YTMusicAPI.shared

        // Load each section independently so one failure doesn't block the others.
        do { likedSongs = try await api.getLikedSongs(limit: 50) } catch { /* non-fatal */ }
        do { playlists = try await api.getLibraryPlaylists(limit: 50) } catch { /* non-fatal */ }
        do { artists = try await api.getLibraryArtists(limit: 50) } catch { /* non-fatal */ }
        do { albums = try await api.getLibraryAlbums(limit: 50) } catch { /* non-fatal */ }

        // Only show an error if everything failed (all sections empty).
        if likedSongs.isEmpty && playlists.isEmpty && artists.isEmpty && albums.isEmpty {
            libraryError = "Could not load your library. Check your connection and sign in again if needed."
        }
        isLoadingLibrary = false
    }

    private func deleteEntries(at offsets: IndexSet) {
        for index in offsets {
            let entry = downloads[index]
            try? DownloadManager.shared.delete(videoId: entry.videoId)
        }
        Task { await refresh() }
    }
}



