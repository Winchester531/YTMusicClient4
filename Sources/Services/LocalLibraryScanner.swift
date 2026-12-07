import Foundation
import AVFoundation

/// Scans user-selected local folders for audio files and builds playable Track objects.
///
/// Each scanned file is represented as a `Track` whose `videoId` is a stable synthetic id
/// (e.g. "local-<hash>") so it can be played through the normal PlayerManager path. The actual
/// file URL is kept in an internal map that PlayerManager consults before falling back to remote streams.
final class LocalLibraryScanner {
    static let shared = LocalLibraryScanner()

    private init() {}

    /// Audio extensions we consider playable (case-insensitive).
    private let audioExtensions: Set<String> = ["mp3", "m4a", "aac", "wav", "flac", "ogg", "caf", "opus"]

    /// videoId -> local file URL for tracks produced by this scanner.
    private(set) var localFileURLs: [String: URL] = [:]

    /// Scan all configured local folders and return the discovered audio files as Tracks.
    func scan() async -> [Track] {
        let settings = AppSettings.shared
        let folderURLs = settings.resolveLocalFolders()
        var tracks: [Track] = []
        var urls: [String: URL] = [:]

        for folderURL in folderURLs {
            _ = folderURL.startAccessingSecurityScopedResource()
            defer { folderURL.stopAccessingSecurityScopedResource() }

            let files = findAudioFiles(in: folderURL)
            for fileURL in files {
                let videoId = "local-\(stableHash(for: fileURL.path))"
                urls[videoId] = fileURL
                let title = displayTitle(for: fileURL)
                let duration = await durationSeconds(of: fileURL)
                tracks.append(Track(
                    videoId: videoId,
                    title: title,
                    artists: [],
                    album: nil,
                    thumbnails: [],
                    durationSeconds: duration,
                    isExplicit: false
                ))
            }
        }

        localFileURLs = urls
        return tracks.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// Look up the local file URL for a track produced by this scanner (nil if not found / stale).
    /// Does NOT start security scope — caller is responsible for `startAccessingSecurityScopedResource`/`stopAccessingSecurityScopedResource`.
    func url(for videoId: String) -> URL? {
        guard let url = localFileURLs[videoId] else { return nil }
        // Verify the file still exists; otherwise drop it from the map.
        if FileManager.default.fileExists(atPath: url.path) {
            return url
        } else {
            localFileURLs[videoId] = nil
            return nil
        }
    }

    // MARK: - Private helpers

    private func findAudioFiles(in folderURL: URL) -> [URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileExtensionKey]
        guard let enumerator = FileManager.default.enumerator(at: folderURL, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return [] }
        var results: [URL] = []
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true else { continue }
            let ext = (values.fileExtension ?? fileURL.pathExtension).lowercased()
            if audioExtensions.contains(ext) { results.append(fileURL) }
        }
        return results
    }

    private func displayTitle(for url: URL) -> String {
        let name = url.deletingPathExtension().lastPathComponent
        // Strip common "Artist - Title" prefixes for a cleaner display (keeps the full string otherwise).
        return name.isEmpty ? url.lastPathComponent : name
    }

    private func durationSeconds(of url: URL) async -> Int? {
        let asset = AVURLAsset(url: url)
        do {
            let duration = try await asset.load(.duration)
            let seconds = CMTimeGetSeconds(duration)
            if seconds.isFinite && seconds > 0 { return Int(seconds) }
        } catch { /* ignore */ }
        return nil
    }

    private func stableHash(for path: String) -> String {
        // Simple FNV-1a hash of the file path for a stable synthetic videoId.
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in path.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x100000001b3
        }
        return String(hash, radix: 16)
    }
}

