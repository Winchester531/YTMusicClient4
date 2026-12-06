import Foundation

/// Manages downloaded tracks on disk (Documents/Downloads).
final class DownloadManager {
    static let shared = DownloadManager()

    private init() {}

    // MARK: - Paths

    /// The directory where downloaded audio files live.
    var downloadsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// The JSON file that stores the list of downloaded tracks.
    private var libraryFileURL: URL {
        downloadsDirectory.appendingPathComponent("library.json")
    }

    // MARK: - Library persistence

    func loadLibrary() -> [DownloadedTrack] {
        guard let data = try? Data(contentsOf: libraryFileURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([DownloadedTrack].self, from: data)) ?? []
    }

    func saveLibrary(_ tracks: [DownloadedTrack]) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(tracks) {
            try? data.write(to: libraryFileURL, options: .atomic)
        }
    }

    func isDownloaded(videoId: String) -> Bool {
        loadLibrary().contains { $0.videoId == videoId }
    }

    // MARK: - Downloading

    /// Download a track's audio stream to disk. Returns the local file URL on success.
    func download(track: Track, progress: ((Double) -> Void)? = nil) async throws -> DownloadedTrack {
        let api = YTMusicAPI.shared
        guard let url = try await api.getStreamURL(videoId: track.videoId) else {
            throw YTMusicError.noStreamsAvailable
        }

        // Build a safe file name from the videoId (avoids filesystem issues with titles).
        let ext = url.pathExtension.isEmpty ? "m4a" : url.pathExtension
        let fileName = "\(track.videoId).\(ext)"
        let destURL = downloadsDirectory.appendingPathComponent(fileName)

        // If already downloaded, just return the existing entry.
        if FileManager.default.fileExists(atPath: destURL.path) {
            var library = loadLibrary()
            if let existing = library.first(where: { $0.videoId == track.videoId }) {
                return existing
            } else {
                let entry = makeEntry(track: track, fileName: fileName)
                library.append(entry)
                saveLibrary(library)
                return entry
            }
        }

        // Download with progress tracking via URLSession data task (iOS 15 compatible).
        let (localURL, _) = try await downloadWithProgress(from: url, to: destURL, progress: progress)

        var library = loadLibrary()
        if !library.contains(where: { $0.videoId == track.videoId }) {
            let entry = makeEntry(track: track, fileName: fileName)
            library.append(entry)
            saveLibrary(library)
        }
        return loadLibrary().first(where: { $0.videoId == track.videoId }) ?? makeEntry(track: track, fileName: fileName)
    }

    /// Delete a downloaded track (file + library entry).
    func delete(videoId: String) throws {
        var library = loadLibrary()
        guard let idx = library.firstIndex(where: { $0.videoId == videoId }) else { return }
        let fileName = library[idx].fileName
        let fileURL = downloadsDirectory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: fileURL)
        library.remove(at: idx)
        saveLibrary(library)
    }

    /// Get the local file URL for a downloaded track, or nil if missing.
    func localFileURL(for videoId: String) -> URL? {
        guard let entry = loadLibrary().first(where: { $0.videoId == videoId }) else { return nil }
        let url = downloadsDirectory.appendingPathComponent(entry.fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    // MARK: - Private helpers

    private func makeEntry(track: Track, fileName: String) -> DownloadedTrack {
        DownloadedTrack(
            videoId: track.videoId,
            title: track.title,
            artistNames: track.artistNames,
            albumName: track.album?.name,
            thumbnailURLString: track.bestThumbnailURL?.absoluteString,
            fileName: fileName,
            durationSeconds: track.durationSeconds,
            downloadedAt: Date()
        )
    }

    private func downloadWithProgress(from url: URL, to destURL: URL, progress: ((Double) -> Void)?) async throws -> (URL, Int64) {
        let session = URLSession.shared
        // Use data task with a simple progress callback via AsyncStream-free approach.
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw YTMusicError.network("HTTP error downloading stream")
        }
        try data.write(to: destURL, options: .atomic)
        progress?(1.0)
        return (destURL, Int64(data.count))
    }
}

