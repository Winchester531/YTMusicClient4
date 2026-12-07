import Foundation

/// Helpers to parse the user's YouTube Music library (liked songs + albums + playlists + artists).
extension YTMusicAPI {

    // MARK: - Liked songs (VLLM / LM playlist)

    /// Parse liked-song tracks from a "browse" response for the LM playlist.
    func parseLibrarySongs(_ json: [String: Any], limit: Int) -> [Track] {
        var results: [Track] = []
        let seen = NSMutableSet()

        func walk(_ node: Any) {
            if results.count >= limit * 2 { return }
            if let dict = node as? [String: Any] {
                if let item = dict["musicResponsiveListItemRenderer"] as? [String: Any],
                   let track = parseLibrarySongRow(item) {
                    if !seen.contains(track.videoId) { seen.add(track.videoId); results.append(track) }
                } else if let item = dict["compactMusicVideoRenderer"] as? [String: Any],
                   let track = parseLibraryCompactVideoRow(item) {
                    if !seen.contains(track.videoId) { seen.add(track.videoId); results.append(track) }
                } else if let item = dict["gridMusicVideoRenderer"] as? [String: Any],
                   let track = parseLibraryCompactVideoRow(item) {
                    if !seen.contains(track.videoId) { seen.add(track.videoId); results.append(track) }
                } else if let item = dict["musicTwoRowItemRenderer"] as? [String: Any],
                   let track = parseLibraryTwoRowSongRow(item) {
                    if !seen.contains(track.videoId) { seen.add(track.videoId); results.append(track) }
                }
                for (_, v) in dict { walk(v) }
            } else if let arr = node as? [Any] {
                for v in arr { walk(v) }
            }
        }

        walk(json)
        return Array(results.prefix(limit))
    }
    private func parseLibrarySongRow(_ item: [String: Any]) -> Track? {
        guard let flexColumns = item["flexColumns"] as? [[String: Any]] else { return nil }
        var title = ""
        if let col0 = flexColumns.first,
           let renderer = col0["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = renderer["text"] as? [String: Any] {
            title = (text["runs"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined() ?? ""
        }
        guard !title.isEmpty else { return nil }

        var subtitle = ""
        if flexColumns.count > 1 {
            let col1 = flexColumns[1]
            if let renderer = col1["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
               let text = renderer["text"] as? [String: Any] {
                subtitle = (text["runs"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined() ?? ""
            }
        }

        let videoId = findVideoId(in: item)
        guard let vid = videoId else { return nil }

        var thumbURL: URL? = nil
        if let inner = (item["thumbnail"] as? [String: Any]) {
            thumbURL = extractBestThumbnail(from: inner)
        }

        var durationSeconds: Int? = nil
        for col in flexColumns.reversed() {
            if let r = col["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
               let text = r["text"] as? [String: Any],
               let runs = text["runs"] as? [[String: Any]] {
                for run in runs {
                    if let t = run["text"] as? String, t.contains(":") {
                        durationSeconds = parseDurationText(t); break
                    }
                }
                if durationSeconds != nil { break }
            }
        }

        let artists: [Artist] = subtitle.isEmpty ? [] : [Artist(name: subtitle, id: nil)]
        return Track(videoId: vid, title: title, artists: artists, album: nil,
                     thumbnails: thumbURL.map { [Thumbnail(url: $0.absoluteString, width: 60, height: 60)] } ?? [],
                     durationSeconds: durationSeconds, isExplicit: false)
    }
    private func parseLibraryCompactVideoRow(_ item: [String: Any]) -> Track? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }
        guard let vid = findVideoId(in: item) else { return nil }
        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        var durationSeconds: Int? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let t = run["text"] as? String, t.contains(":") { durationSeconds = parseDurationText(t); break }
            }
        }
        return Track(videoId: vid, title: title, artists: [], album: nil,
                     thumbnails: thumbURL.map { [Thumbnail(url: $0.absoluteString, width: 60, height: 60)] } ?? [],
                     durationSeconds: durationSeconds, isExplicit: false)
    }

    private func parseLibraryTwoRowSongRow(_ item: [String: Any]) -> Track? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }
        guard let vid = findVideoId(in: item) else { return nil }
        let thumbURL = extractBestThumbnail(from: item["thumbnailRenderer"] as? [String: Any] ?? item["thumbnail"] as? [String: Any])
        var durationSeconds: Int? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let t = run["text"] as? String, t.contains(":") { durationSeconds = parseDurationText(t); break }
            }
        }
        return Track(videoId: vid, title: title, artists: [], album: nil,
                     thumbnails: thumbURL.map { [Thumbnail(url: $0.absoluteString, width: 60, height: 60)] } ?? [],
                     durationSeconds: durationSeconds, isExplicit: false)
    }
    // MARK: - Library albums (FEmusic_liked_albums)

    /// Parse library albums from a "browse" response.
    func parseLibraryAlbums(_ json: [String: Any], limit: Int) -> [LibraryAlbum] {
        var results: [LibraryAlbum] = []
        let seen = NSMutableSet()

        func walk(_ node: Any) {
            if results.count >= limit * 2 { return }
            if let dict = node as? [String: Any] {
                if let item = dict["musicTwoRowItemRenderer"] as? [String: Any],
                   let album = parseLibraryAlbumRow(item) {
                    if !seen.contains(album.browseId) { seen.add(album.browseId); results.append(album) }
                } else if let item = dict["musicResponsiveListItemRenderer"] as? [String: Any],
                   let album = parseLibraryAlbumRowFromFlexColumns(item) {
                    if !seen.contains(album.browseId) { seen.add(album.browseId); results.append(album) }
                } else if let item = dict["gridMusicTwoRowItemRenderer"] as? [String: Any],
                   let album = parseLibraryAlbumRow(item) {
                    if !seen.contains(album.browseId) { seen.add(album.browseId); results.append(album) }
                }
                for (_, v) in dict { walk(v) }
            } else if let arr = node as? [Any] {
                for v in arr { walk(v) }
            }
        }

        walk(json)
        return Array(results.prefix(limit))
    }
    private func parseLibraryAlbumRow(_ item: [String: Any]) -> LibraryAlbum? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }

        var browseId: String? = nil
        if let runs = (item["title"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any],
                   let id = browse["browseId"] as? String {
                    browseId = id; break
                }
            }
        }
        if browseId == nil, let nav = item["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any] {
            browseId = browse["browseId"] as? String
        }
        guard let id = browseId else { return nil }

        var subtitle: String? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            let text = runs.compactMap { $0["text"] as? String }.joined()
            subtitle = text.isEmpty ? nil : text
        } else if let simple = (item["subtitle"] as? [String: Any])?["simpleText"] as? String, !simple.isEmpty {
            subtitle = simple
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnailRenderer"] as? [String: Any] ?? item["thumbnail"] as? [String: Any])
        return LibraryAlbum(browseId: id, title: title, subtitle: subtitle, thumbnailURL: thumbURL)
    }
    private func parseLibraryAlbumRowFromFlexColumns(_ item: [String: Any]) -> LibraryAlbum? {
        guard let flexColumns = item["flexColumns"] as? [[String: Any]] else { return nil }
        var title = ""
        if let col0 = flexColumns.first,
           let renderer = col0["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = renderer["text"] as? [String: Any] {
            title = (text["runs"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined() ?? ""
        }
        guard !title.isEmpty else { return nil }

        var browseId: String? = nil
        if let col0 = flexColumns.first,
           let renderer = col0["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = renderer["text"] as? [String: Any],
           let runArr = text["runs"] as? [[String: Any]] {
            for run in runArr {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any],
                   let id = browse["browseId"] as? String {
                    browseId = id; break
                }
            }
        }
        if browseId == nil, let nav = item["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any] {
            browseId = browse["browseId"] as? String
        }
        guard let id = browseId else { return nil }

        var subtitle: String? = nil
        if flexColumns.count > 1 {
            let col1 = flexColumns[1]
            if let renderer = col1["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
               let text = renderer["text"] as? [String: Any] {
                let s = (text["runs"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined() ?? ""
                subtitle = s.isEmpty ? nil : s
            }
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return LibraryAlbum(browseId: id, title: title, subtitle: subtitle, thumbnailURL: thumbURL)
    }

    // MARK: - Library playlists (FEmusic_liked_playlists)

    /// Parse library playlists from a "browse" response.
    func parseLibraryPlaylists(_ json: [String: Any], limit: Int) -> [LibraryPlaylist] {
        var results: [LibraryPlaylist] = []
        let seen = NSMutableSet()

        func walk(_ node: Any) {
            if results.count >= limit * 2 { return }
            if let dict = node as? [String: Any] {
                if let item = dict["musicTwoRowItemRenderer"] as? [String: Any],
                   let playlist = parseLibraryPlaylistRow(item) {
                    if !seen.contains(playlist.playlistId) { seen.add(playlist.playlistId); results.append(playlist) }
                } else if let item = dict["gridMusicPlaylistRenderer"] as? [String: Any],
                   let playlist = parseLibraryGridPlaylistRow(item) {
                    if !seen.contains(playlist.playlistId) { seen.add(playlist.playlistId); results.append(playlist) }
                } else if let item = dict["musicResponsiveListItemRenderer"] as? [String: Any],
                   let playlist = parseLibraryPlaylistRowFromFlexColumns(item) {
                    if !seen.contains(playlist.playlistId) { seen.add(playlist.playlistId); results.append(playlist) }
                } else if let item = dict["compactMusicVideoRenderer"] as? [String: Any],
                   let playlist = parseLibraryCompactPlaylistRow(item) {
                    if !seen.contains(playlist.playlistId) { seen.add(playlist.playlistId); results.append(playlist) }
                }
                for (_, v) in dict { walk(v) }
            } else if let arr = node as? [Any] {
                for v in arr { walk(v) }
            }
        }

        walk(json)
        return Array(results.prefix(limit))
    }


    private func parseLibraryPlaylistRow(_ item: [String: Any]) -> LibraryPlaylist? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }

        var playlistId: String? = nil
        if let nav = item["navigationEndpoint"] as? [String: Any],
           let watch = nav["watchPlaylistEndpoint"] as? [String: Any] {
            playlistId = watch["playlistId"] as? String
        } else if let runs = (item["title"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let watch = nav["watchPlaylistEndpoint"] as? [String: Any] {
                    playlistId = watch["playlistId"] as? String; break
                } else if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any] {
                    if let pid = browse["browseId"] as? String, pid.hasPrefix("PL") {
                        playlistId = pid; break
                    }
                }
            }
        }
        guard let id = playlistId else { return nil }

        var subtitle: String? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            let text = runs.compactMap { $0["text"] as? String }.joined()
            subtitle = text.isEmpty ? nil : text
        } else if let simple = (item["subtitle"] as? [String: Any])?["simpleText"] as? String, !simple.isEmpty {
            subtitle = simple
        }

        var trackCount: Int? = nil
        if let s = subtitle {
            let digits = s.filter({ $0.isNumber })
            trackCount = Int(digits)
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnailRenderer"] as? [String: Any] ?? item["thumbnail"] as? [String: Any])
        return LibraryPlaylist(playlistId: id, title: title, subtitle: subtitle, trackCount: trackCount, thumbnailURL: thumbURL)
    }


    private func parseLibraryGridPlaylistRow(_ item: [String: Any]) -> LibraryPlaylist? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }

        var playlistId: String? = nil
        if let nav = item["navigationEndpoint"] as? [String: Any],
           let watch = nav["watchPlaylistEndpoint"] as? [String: Any] {
            playlistId = watch["playlistId"] as? String
        } else if let runs = (item["title"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let watch = nav["watchPlaylistEndpoint"] as? [String: Any] {
                    playlistId = watch["playlistId"] as? String; break
                }
            }
        }
        guard let id = playlistId else { return nil }

        var subtitle: String? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            let text = runs.compactMap { $0["text"] as? String }.joined()
            subtitle = text.isEmpty ? nil : text
        } else if let simple = (item["subtitle"] as? [String: Any])?["simpleText"] as? String, !simple.isEmpty {
            subtitle = simple
        }

        var trackCount: Int? = nil
        if let s = subtitle {
            let digits = s.filter({ $0.isNumber })
            trackCount = Int(digits)
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnailRenderer"] as? [String: Any] ?? item["thumbnail"] as? [String: Any])
        return LibraryPlaylist(playlistId: id, title: title, subtitle: subtitle, trackCount: trackCount, thumbnailURL: thumbURL)
    }

    private func parseLibraryCompactPlaylistRow(_ item: [String: Any]) -> LibraryPlaylist? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }

        var playlistId: String? = nil
        if let nav = item["navigationEndpoint"] as? [String: Any],
           let watch = nav["watchPlaylistEndpoint"] as? [String: Any] {
            playlistId = watch["playlistId"] as? String
        } else if let runs = (item["title"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let watch = nav["watchPlaylistEndpoint"] as? [String: Any] {
                    playlistId = watch["playlistId"] as? String; break
                }
            }
        }
        guard let id = playlistId else { return nil }

        var subtitle: String? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            let text = runs.compactMap { $0["text"] as? String }.joined()
            subtitle = text.isEmpty ? nil : text
        } else if let simple = (item["subtitle"] as? [String: Any])?["simpleText"] as? String, !simple.isEmpty {
            subtitle = simple
        }

        var trackCount: Int? = nil
        if let s = subtitle {
            let digits = s.filter({ $0.isNumber })
            trackCount = Int(digits)
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return LibraryPlaylist(playlistId: id, title: title, subtitle: subtitle, trackCount: trackCount, thumbnailURL: thumbURL)
    }


    private func parseLibraryPlaylistRowFromFlexColumns(_ item: [String: Any]) -> LibraryPlaylist? {
        guard let flexColumns = item["flexColumns"] as? [[String: Any]] else { return nil }
        var title = ""
        if let col0 = flexColumns.first,
           let renderer = col0["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = renderer["text"] as? [String: Any] {
            title = (text["runs"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined() ?? ""
        }
        guard !title.isEmpty else { return nil }

        var playlistId: String? = nil
        if let col0 = flexColumns.first,
           let renderer = col0["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = renderer["text"] as? [String: Any],
           let runArr = text["runs"] as? [[String: Any]] {
            for run in runArr {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let watch = nav["watchPlaylistEndpoint"] as? [String: Any] {
                    playlistId = watch["playlistId"] as? String; break
                } else if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any] {
                    if let pid = browse["browseId"] as? String, pid.hasPrefix("PL") {
                        playlistId = pid; break
                    }
                }
            }
        }
        if playlistId == nil, let nav = item["navigationEndpoint"] as? [String: Any],
           let watch = nav["watchPlaylistEndpoint"] as? [String: Any] {
            playlistId = watch["playlistId"] as? String
        }
        guard let id = playlistId else { return nil }

        var subtitle: String? = nil
        if flexColumns.count > 1 {
            let col1 = flexColumns[1]
            if let renderer = col1["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
               let text = renderer["text"] as? [String: Any] {
                let s = (text["runs"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined() ?? ""
                subtitle = s.isEmpty ? nil : s
            }
        }

        var trackCount: Int? = nil
        if let s = subtitle {
            let digits = s.filter({ $0.isNumber })
            trackCount = Int(digits)
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return LibraryPlaylist(playlistId: id, title: title, subtitle: subtitle, trackCount: trackCount, thumbnailURL: thumbURL)
    }


    // MARK: - Library artists (FEmusic_liked_artists)

    /// Parse library artists from a "browse" response.
    func parseLibraryArtists(_ json: [String: Any], limit: Int) -> [LibraryArtist] {
        var results: [LibraryArtist] = []
        let seen = NSMutableSet()

        func walk(_ node: Any) {
            if results.count >= limit * 2 { return }
            if let dict = node as? [String: Any] {
                if let item = dict["musicTwoRowItemRenderer"] as? [String: Any],
                   let artist = parseLibraryArtistRow(item) {
                    if !seen.contains(artist.browseId) { seen.add(artist.browseId); results.append(artist) }
                } else if let item = dict["gridMusicArtistRenderer"] as? [String: Any],
                   let artist = parseLibraryGridArtistRow(item) {
                    if !seen.contains(artist.browseId) { seen.add(artist.browseId); results.append(artist) }
                } else if let item = dict["musicResponsiveListItemRenderer"] as? [String: Any],
                   let artist = parseLibraryArtistRowFromFlexColumns(item) {
                    if !seen.contains(artist.browseId) { seen.add(artist.browseId); results.append(artist) }
                } else if let item = dict["compactMusicVideoRenderer"] as? [String: Any],
                   let artist = parseLibraryCompactArtistRow(item) {
                    if !seen.contains(artist.browseId) { seen.add(artist.browseId); results.append(artist) }
                } else if let item = dict["musicCardShelfRenderer"] as? [String: Any],
                   let artist = parseLibraryArtistRowFromCardShelf(item) {
                    if !seen.contains(artist.browseId) { seen.add(artist.browseId); results.append(artist) }
                }
                for (_, v) in dict { walk(v) }
            } else if let arr = node as? [Any] {
                for v in arr { walk(v) }
            }
        }

        walk(json)
        return Array(results.prefix(limit))
    }


    private func parseLibraryArtistRow(_ item: [String: Any]) -> LibraryArtist? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }

        var browseId: String? = nil
        if let nav = item["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any] {
            browseId = browse["browseId"] as? String
        } else if let runs = (item["title"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any] {
                    browseId = browse["browseId"] as? String; break
                }
            }
        }
        guard let id = browseId else { return nil }

        var subtitle: String? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            let text = runs.compactMap { $0["text"] as? String }.joined()
            subtitle = text.isEmpty ? nil : text
        } else if let simple = (item["subtitle"] as? [String: Any])?["simpleText"] as? String, !simple.isEmpty {
            subtitle = simple
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnailRenderer"] as? [String: Any] ?? item["thumbnail"] as? [String: Any])
        return LibraryArtist(browseId: id, title: title, subtitle: subtitle, thumbnailURL: thumbURL)
    }

    private func parseLibraryGridArtistRow(_ item: [String: Any]) -> LibraryArtist? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }

        var browseId: String? = nil
        if let nav = item["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any] {
            browseId = browse["browseId"] as? String
        } else if let runs = (item["title"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any] {
                    browseId = browse["browseId"] as? String; break
                }
            }
        }
        guard let id = browseId else { return nil }

        var subtitle: String? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            let text = runs.compactMap { $0["text"] as? String }.joined()
            subtitle = text.isEmpty ? nil : text
        } else if let simple = (item["subtitle"] as? [String: Any])?["simpleText"] as? String, !simple.isEmpty {
            subtitle = simple
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnailRenderer"] as? [String: Any] ?? item["thumbnail"] as? [String: Any])
        return LibraryArtist(browseId: id, title: title, subtitle: subtitle, thumbnailURL: thumbURL)
    }


    private func parseLibraryCompactArtistRow(_ item: [String: Any]) -> LibraryArtist? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }

        var browseId: String? = nil
        if let nav = item["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any] {
            browseId = browse["browseId"] as? String
        } else if let runs = (item["title"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any] {
                    browseId = browse["browseId"] as? String; break
                }
            }
        }
        guard let id = browseId else { return nil }

        var subtitle: String? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            let text = runs.compactMap { $0["text"] as? String }.joined()
            subtitle = text.isEmpty ? nil : text
        } else if let simple = (item["subtitle"] as? [String: Any])?["simpleText"] as? String, !simple.isEmpty {
            subtitle = simple
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return LibraryArtist(browseId: id, title: title, subtitle: subtitle, thumbnailURL: thumbURL)
    }

    private func parseLibraryArtistRowFromFlexColumns(_ item: [String: Any]) -> LibraryArtist? {
        guard let flexColumns = item["flexColumns"] as? [[String: Any]] else { return nil }
        var title = ""
        if let col0 = flexColumns.first,
           let renderer = col0["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = renderer["text"] as? [String: Any] {
            title = (text["runs"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined() ?? ""
        }
        guard !title.isEmpty else { return nil }

        var browseId: String? = nil
        if let col0 = flexColumns.first,
           let renderer = col0["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = renderer["text"] as? [String: Any],
           let runArr = text["runs"] as? [[String: Any]] {
            for run in runArr {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any] {
                    browseId = browse["browseId"] as? String; break
                }
            }
        }
        if browseId == nil, let nav = item["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any] {
            browseId = browse["browseId"] as? String
        }
        guard let id = browseId else { return nil }

        var subtitle: String? = nil
        if flexColumns.count > 1 {
            let col1 = flexColumns[1]
            if let renderer = col1["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
               let text = renderer["text"] as? [String: Any] {
                let s = (text["runs"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined() ?? ""
                subtitle = s.isEmpty ? nil : s
            }
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return LibraryArtist(browseId: id, title: title, subtitle: subtitle, thumbnailURL: thumbURL)
    }

    private func parseLibraryArtistRowFromCardShelf(_ item: [String: Any]) -> LibraryArtist? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }

        var browseId: String? = nil
        if let runs = (item["title"] as? [String: Any])?["runs"] as? [[String: Any]] {
            for run in runs {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any] {
                    browseId = browse["browseId"] as? String; break
                }
            }
        }
        guard let id = browseId else { return nil }

        var subtitle: String? = nil
        if let runs = (item["subtitle"] as? [String: Any])?["runs"] as? [[String: Any]] {
            let text = runs.compactMap { $0["text"] as? String }.joined()
            subtitle = text.isEmpty ? nil : text
        } else if let simple = (item["subtitle"] as? [String: Any])?["simpleText"] as? String, !simple.isEmpty {
            subtitle = simple
        }

        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return LibraryArtist(browseId: id, title: title, subtitle: subtitle, thumbnailURL: thumbURL)
    }

    // MARK: - Helpers

    // (parseDurationText is defined in DurationParser.swift and shared across all YTMusicAPI extensions.)
}
