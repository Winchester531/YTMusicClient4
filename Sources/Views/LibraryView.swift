import SwiftUI

/// Library tab — shows downloaded tracks (offline playback) with delete option.
struct LibraryView: View {
    @EnvironmentObject var player: PlayerManager
    @State private var downloads: [DownloadedTrack] = []
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView().scaleEffect(1.5)
                } else if downloads.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "arrow.down.circle")
                            .font(.system(size: 60))
                            .foregroundColor(.secondary.opacity(0.5))
                        Text("No downloads yet")
                            .font(.title3)
                            .bold()
                        Text("Tap the download button on any track to save it for offline listening.")
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 32)
                    }
                } else {
                    List {
                        Section(header: Text("Downloaded (\(downloads.count))")) {
                            ForEach(downloads) { entry in
                                DownloadedTrackRow(entry: entry)
                            }
                            .onDelete(perform: deleteEntries)
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Library")
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .task { await refresh() }
    }

    private func refresh() async {
        isLoading = true
        downloads = DownloadManager.shared.loadLibrary()
            .sorted { $0.downloadedAt > $1.downloadedAt }
        isLoading = false
    }

    private func deleteEntries(at offsets: IndexSet) {
        for index in offsets {
            let entry = downloads[index]
            try? DownloadManager.shared.delete(videoId: entry.videoId)
        }
        Task { await refresh() }
    }
}
