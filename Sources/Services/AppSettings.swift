import Foundation
import SwiftUI

/// Persisted user preferences for the app (download folder, local folders, toggles).
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private enum Key {
        static let downloadFolderBookmark = "settings.downloadFolderBookmark"
        static let localFoldersBookmarks = "settings.localFoldersBookmarks"
        static let backgroundPlaybackEnabled = "settings.backgroundPlaybackEnabled"
        static let autoplayEnabled = "settings.autoplayEnabled"
    }

    @Published var downloadFolderBookmark: Data? {
        didSet { persist(downloadFolderBookmark, key: Key.downloadFolderBookmark) }
    }
    @Published var localFoldersBookmarks: [Data] {
        didSet { persist(localFoldersBookmarks, key: Key.localFoldersBookmarks) }
    }
    @Published var backgroundPlaybackEnabled: Bool {
        didSet { persist(backgroundPlaybackEnabled, key: Key.backgroundPlaybackEnabled) }
    }
    @Published var autoplayEnabled: Bool {
        didSet { persist(autoplayEnabled, key: Key.autoplayEnabled) }
    }

    private init() {
        let defaults = UserDefaults.standard
        self.downloadFolderBookmark = defaults.data(forKey: Key.downloadFolderBookmark)
        self.localFoldersBookmarks = (defaults.array(forKey: Key.localFoldersBookmarks) as? [Data]) ?? []
        if defaults.object(forKey: Key.backgroundPlaybackEnabled) == nil {
            self.backgroundPlaybackEnabled = true
        } else {
            self.backgroundPlaybackEnabled = defaults.bool(forKey: Key.backgroundPlaybackEnabled)
        }
        if defaults.object(forKey: Key.autoplayEnabled) == nil {
            self.autoplayEnabled = true
        } else {
            self.autoplayEnabled = defaults.bool(forKey: Key.autoplayEnabled)
        }
    }

    private func persist<T>(_ value: T?, key: String) {
        let defaults = UserDefaults.standard
        if let v = value as? Data {
            defaults.set(v, forKey: key)
        } else if let arr = value as? [Data] {
            defaults.set(arr, forKey: key)
        } else if let b = value as? Bool {
            defaults.set(b, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
    // MARK: - Security-scoped URL resolution

    /// Resolve the download folder bookmark to a URL (caller must hold security scope).
    func resolveDownloadFolder() -> URL? {
        guard let bookmark = downloadFolderBookmark else { return nil }
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &isStale) else {
            return nil
        }
        if isStale { refreshDownloadFolderBookmark() }
        return url
    }

    /// Resolve all local-folder bookmarks to URLs. Caller must call startAccessingSecurityScopedResource on each and stop when done.
    func resolveLocalFolders() -> [URL] {
        var results: [URL] = []
        for bookmark in localFoldersBookmarks {
            if let url = try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: nil) {
                results.append(url)
            }
        }
        return results
    }

    private func refreshDownloadFolderBookmark() {
        guard let url = resolveDownloadFolderUnsafe() else { return }
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }
        do {
            let newBookmark = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
            downloadFolderBookmark = newBookmark
        } catch { /* ignore */ }
    }

    private func resolveDownloadFolderUnsafe() -> URL? {
        guard let bookmark = downloadFolderBookmark else { return nil }
        var isStale = false
        return try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &isStale)
    }

    // MARK: - Folder picking (called from SettingsView after a document-picker result)

    /// Store a new download folder URL as a security-scoped bookmark. Pass nil to reset to default.
    func setDownloadFolder(_ url: URL?) {
        guard let url = url else {
            downloadFolderBookmark = nil
            return
        }
        // Hold security scope while creating the bookmark, then release it (the bookmark persists).
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }
        do {
            let bookmark = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
            downloadFolderBookmark = bookmark
        } catch {
            downloadFolderBookmark = nil
        }
    }

    /// Add a local-folder URL (deduplicated by resolved path) as a security-scoped bookmark.
    func addLocalFolder(_ url: URL?) {
        guard let url = url else { return }
        for existing in resolveLocalFolders() {
            if existing.standardizedFileURL == url.standardizedFileURL { return }
        }
        // Hold security scope while creating the bookmark, then release it (the bookmark persists).
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }
        do {
            let bookmark = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
            localFoldersBookmarks.append(bookmark)
        } catch { /* ignore */ }
    }

    /// Remove a local folder by its resolved URL (matched against existing bookmarks).
    func removeLocalFolder(_ url: URL) {
        let target = url.standardizedFileURL
        var kept: [Data] = []
        for bookmark in localFoldersBookmarks {
            if let resolved = try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: nil),
               resolved.standardizedFileURL != target {
                kept.append(bookmark)
            }
        }
        localFoldersBookmarks = kept
    }

}

