import Foundation

/// Helpers to walk the nested JSON returned by YouTube Music's Innertube API and
/// extract structured data (tracks, search results). Kept separate from the network layer.
extension YTMusicAPI {

    // MARK: - Search parsing

    func parseSearchResults(_ json: [String: Any], limit: Int) -> [SearchResult] {
        var results: [SearchResult] = []
        let seen = NSMutableSet()

        func walk(_ node: Any) {
            if results.count >= limit * 2 { return }
            if let dict = node as? [String: Any] {
                if let item = dict["musicResponsiveListItemRenderer"] as? [String: Any] {
                    if let r = parseResponsiveListItem(item), !seen.contains(r.id) {
                        seen.add(r.id); results.append(r)
                    }
                } else if let item = dict["compactMusicVideoRenderer"] as? [String: Any] {
                    if let r = parseCompactVideoItem(item), !seen.contains(r.id) {
                        seen.add(r.id); results.append(r)
                    }
                } else if let item = dict["gridMusicVideoRenderer"] as? [String: Any] {
                    if let r = parseGridVideoItem(item), !seen.contains(r.id) {
                        seen.add(r.id); results.append(r)
                    }
                } else if let item = dict["musicCardShelfRenderer"] as? [String: Any] {
                    if let r = parseCardShelf(item), !seen.contains(r.id) {
                        seen.add(r.id); results.append(r)
                    }
                } else if let item = dict["playlistRenderer"] as? [String: Any] {
                    if let r = parsePlaylistItem(item), !seen.contains(r.id) {
                        seen.add(r.id); results.append(r)
                    }
                } else if let item = dict["artistRenderer"] as? [String: Any] {
                    if let r = parseArtistItem(item), !seen.contains(r.id) {
                        seen.add(r.id); results.append(r)
                    }
                } else if let item = dict["albumRenderer"] as? [String: Any] {
                    if let r = parseAlbumItem(item), !seen.contains(r.id) {
                        seen.add(r.id); results.append(r)
                    }
                }
                for (_, v) in dict { walk(v) }
            } else if let arr = node as? [Any] {
                for v in arr { walk(v) }
            }
        }

        walk(json)
        results.sort { a, b in
            let rank: (SearchResult.Kind) -> Int = { k in
                switch k {
                case .song, .video: return 0
                case .album: return 1
                case .artist: return 2
                case .playlist: return 3
                default: return 4
                }
            }
            return rank(a.kind) < rank(b.kind)
        }
        return Array(results.prefix(limit))
    }

    // MARK: - Responsive list item (song/video result)

    private func parseResponsiveListItem(_ item: [String: Any]) -> SearchResult? {
        guard let flexColumns = item["flexColumns"] as? [[String: Any]] else { return nil }

        var title = ""
        if let col0 = flexColumns.first,
           let renderer = col0["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = renderer["text"] as? [String: Any],
           let runs = text["runs"] as? [[String: Any]] {
            title = runs.compactMap { $0["text"] as? String }.joined()
        }

        var subtitle = ""
        if flexColumns.count > 1 {
            let col1 = flexColumns[1]
            if let renderer = col1["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
               let text = renderer["text"] as? [String: Any],
               let runs = text["runs"] as? [[String: Any]] {
                subtitle = runs.compactMap { $0["text"] as? String }.joined()
            }
        }

        let videoId = findVideoId(in: item)
        guard !title.isEmpty, let vid = videoId else { return nil }

        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])

        return SearchResult(kind: .song, title: title, subtitle: subtitle.isEmpty ? nil : subtitle,
                           videoId: vid, browseId: nil, thumbnailURL: thumbURL)
    }

    // MARK: - Other item parsers

    private func parseCompactVideoItem(_ item: [String: Any]) -> SearchResult? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        let videoId = findVideoId(in: item)
        guard !title.isEmpty, let vid = videoId else { return nil }
        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return SearchResult(kind: .video, title: title, subtitle: nil,
                           videoId: vid, browseId: nil, thumbnailURL: thumbURL)
    }

    private func parseGridVideoItem(_ item: [String: Any]) -> SearchResult? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        let videoId = findVideoId(in: item)
        guard !title.isEmpty, let vid = videoId else { return nil }
        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return SearchResult(kind: .video, title: title, subtitle: nil,
                           videoId: vid, browseId: nil, thumbnailURL: thumbURL)
    }

    private func parseCardShelf(_ item: [String: Any]) -> SearchResult? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }
        var browseId: String? = nil
        if let nav = ((item["title"] as? [String: Any])?["runs"] as? [[String: Any]])?.first?["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any] {
            browseId = browse["browseId"] as? String
        }
        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return SearchResult(kind: .artist, title: title, subtitle: nil,
                           videoId: nil, browseId: browseId, thumbnailURL: thumbURL)
    }

    private func parsePlaylistItem(_ item: [String: Any]) -> SearchResult? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }
        var browseId: String? = nil
        if let nav = item["navigationEndpoint"] as? [String: Any],
           let watch = nav["watchPlaylistEndpoint"] as? [String: Any] {
            browseId = watch["playlistId"] as? String
        }
        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return SearchResult(kind: .playlist, title: title, subtitle: nil,
                           videoId: nil, browseId: browseId, thumbnailURL: thumbURL)
    }

    private func parseArtistItem(_ item: [String: Any]) -> SearchResult? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }
        var browseId: String? = nil
        if let nav = item["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any] {
            browseId = browse["browseId"] as? String
        }
        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return SearchResult(kind: .artist, title: title, subtitle: nil,
                           videoId: nil, browseId: browseId, thumbnailURL: thumbURL)
    }

    private func parseAlbumItem(_ item: [String: Any]) -> SearchResult? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }
        var browseId: String? = nil
        if let nav = item["navigationEndpoint"] as? [String: Any],
           let browse = nav["browseEndpoint"] as? [String: Any] {
            browseId = browse["browseId"] as? String
        }
        let thumbURL = extractBestThumbnail(from: item["thumbnail"] as? [String: Any])
        return SearchResult(kind: .album, title: title, subtitle: nil,
                           videoId: nil, browseId: browseId, thumbnailURL: thumbURL)
    }
}

