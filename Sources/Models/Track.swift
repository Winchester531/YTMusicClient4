import Foundation

/// A single artist credited on a track.
struct Artist: Codable, Identifiable, Hashable {
    let name: String
    let id: String?

    var idString: String { id ?? name }
}

/// An album / release associated with a track.
struct Album: Codable, Identifiable, Hashable {
    let name: String
    let id: String?

    var idString: String { id ?? name }
}

/// A thumbnail image (URL + dimensions).
struct Thumbnail: Codable, Hashable {
    let url: String
    let width: Int
    let height: Int
}

/// A single track / song returned by YouTube Music search or watch-playlist.
struct Track: Codable, Identifiable, Hashable {
    /// The YouTube video ID (used to fetch streams and play).
    let videoId: String
    let title: String
    let artists: [Artist]
    let album: Album?
    let thumbnails: [Thumbnail]
    let durationSeconds: Int?
    /// Optional explicit flag (true if the track is marked explicit).
    let isExplicit: Bool

    var id: String { videoId }

    var artistNames: String { artists.map(\.name).joined(separator: ", ") }

    /// Best thumbnail URL (largest available).
    var bestThumbnailURL: URL? {
        guard let t = thumbnails.max(by: { $0.width < $1.width }) else { return nil }
        // YouTube image URLs sometimes start with "//" (protocol-relative).
        if t.url.hasPrefix("//") {
            return URL(string: "https:" + t.url)
        }
        return URL(string: t.url)
    }

    var durationText: String {
        guard let s = durationSeconds else { return "--:--" }
        let m = s / 60
        let sec = s % 60
        return String(format: "%d:%02d", m, sec)
    }
}

/// A search result item (can be a song, video, album, artist or playlist).
struct SearchResult: Codable, Identifiable, Hashable {
    enum Kind: String, Codable {
        case song
        case video
        case album
        case artist
        case playlist
        case episode
        case podcast
        case other
    }

    let kind: Kind
    let title: String
    let subtitle: String?          // e.g. "Artist • Album" or artist names
    let videoId: String?           // for songs/videos (playable)
    let browseId: String?          // for albums/artists/playlists
    let thumbnailURL: URL?

    var id: String { "\(kind.rawValue)-\(videoId ?? browseId ?? title)" }
}

/// A downloaded track stored locally on disk.
struct DownloadedTrack: Codable, Identifiable, Hashable {
    let videoId: String
    let title: String
    let artistNames: String
    let albumName: String?
    let thumbnailURLString: String?
    /// Relative file name inside the downloads directory.
    let fileName: String
    let durationSeconds: Int?
    let downloadedAt: Date

    var id: String { videoId }

    var thumbnailURL: URL? {
        guard let s = thumbnailURLString else { return nil }
        if s.hasPrefix("//") { return URL(string: "https:" + s) }
        return URL(string: s)
    }
}

/// An album in the user's YouTube Music library (requires sign-in).
struct LibraryAlbum: Identifiable, Hashable {
    let browseId: String
    let title: String
    let subtitle: String?     // e.g. "Artist • Year" or artist names
    let thumbnailURL: URL?

    var id: String { browseId }
}

/// A playlist in the user's YouTube Music library (requires sign-in).
struct LibraryPlaylist: Identifiable, Hashable {
    let playlistId: String
    let title: String
    let subtitle: String?     // e.g. "Artist • N tracks" or owner name
    let trackCount: Int?
    let thumbnailURL: URL?

    var id: String { playlistId }
}

/// An artist in the user's YouTube Music library (requires sign-in).
struct LibraryArtist: Identifiable, Hashable {
    let browseId: String
    let title: String
    let subtitle: String?     // e.g. "N subscribers" or channel handle
    let thumbnailURL: URL?

    var id: String { browseId }
}
