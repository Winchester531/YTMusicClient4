import Foundation

extension YTMusicAPI {

    /// Parse tracks from a watch-playlist (`next` endpoint) response.
    func parseWatchPlaylistTracks(_ json: [String: Any], limit: Int) -> [Track] {
        var tracks: [Track] = []
        let seen = NSMutableSet()

        func walk(_ node: Any) {
            if tracks.count >= limit * 2 { return }
            if let dict = node as? [String: Any] {
                if let item = dict["musicResponsiveListItemRenderer"] as? [String: Any] {
                    if let t = parseTrackFromResponsiveItem(item), !seen.contains(t.videoId) {
                        seen.add(t.videoId); tracks.append(t)
                    }
                } else if let item = dict["playlistPanelVideoRenderer"] as? [String: Any] {
                    if let t = parseTrackFromPlaylistPanelItem(item), !seen.contains(t.videoId) {
                        seen.add(t.videoId); tracks.append(t)
                    }
                } else if let item = dict["compactMusicVideoRenderer"] as? [String: Any] {
                    if let t = parseTrackFromCompactItem(item), !seen.contains(t.videoId) {
                        seen.add(t.videoId); tracks.append(t)
                    }
                } else if let item = dict["gridMusicVideoRenderer"] as? [String: Any] {
                    if let t = parseTrackFromGridItem(item), !seen.contains(t.videoId) {
                        seen.add(t.videoId); tracks.append(t)
                    }
                }
                for (_, v) in dict { walk(v) }
            } else if let arr = node as? [Any] {
                for v in arr { walk(v) }
            }
        }

        walk(json)
        return Array(tracks.prefix(limit))
    }

    // MARK: - Track parsers

    private func parseTrackFromResponsiveItem(_ item: [String: Any]) -> Track? {
        guard let flexColumns = item["flexColumns"] as? [[String: Any]] else { return nil }

        var title = ""
        if let col0 = flexColumns.first,
           let renderer = col0["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
           let text = renderer["text"] as? [String: Any] {
            title = textFromRuns(text) ?? ""
        }

        var artists: [Artist] = []
        if flexColumns.count > 1 {
            let col1 = flexColumns[1]
            if let renderer = col1["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
               let text = renderer["text"] as? [String: Any],
               let runs = text["runs"] as? [[String: Any]] {
                for run in runs {
                    if let nav = run["navigationEndpoint"] as? [String: Any],
                       let browse = nav["browseEndpoint"] as? [String: Any],
                       let name = run["text"] as? String {
                        artists.append(Artist(name: name, id: browse["browseId"] as? String))
                    }
                }
            }
        }

        let videoId = findVideoId(in: item)
        guard !title.isEmpty, let vid = videoId else { return nil }

        let durationSeconds = extractDuration(from: item)
        let thumbs = extractThumbnails(from: item["thumbnail"] as? [String: Any])

        return Track(videoId: vid, title: title, artists: artists, album: nil,
                     thumbnails: thumbs, durationSeconds: durationSeconds, isExplicit: false)
    }

    private func parseTrackFromPlaylistPanelItem(_ item: [String: Any]) -> Track? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }
        let videoId = findVideoId(in: item)
        guard let vid = videoId else { return nil }
        let thumbs = extractThumbnails(from: item["thumbnail"] as? [String: Any])
        var artists: [Artist] = []
        if let subtitle = item["subtitle"] as? [String: Any],
           let runs = subtitle["runs"] as? [[String: Any]] {
            for run in runs {
                if let nav = run["navigationEndpoint"] as? [String: Any],
                   let browse = nav["browseEndpoint"] as? [String: Any],
                   let name = run["text"] as? String {
                    artists.append(Artist(name: name, id: browse["browseId"] as? String))
                }
            }
        }
        let durationSeconds = extractDuration(from: item)
        return Track(videoId: vid, title: title, artists: artists, album: nil,
                     thumbnails: thumbs, durationSeconds: durationSeconds, isExplicit: false)
    }

    private func parseTrackFromCompactItem(_ item: [String: Any]) -> Track? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }
        let videoId = findVideoId(in: item)
        guard let vid = videoId else { return nil }
        let thumbs = extractThumbnails(from: item["thumbnail"] as? [String: Any])
        var artists: [Artist] = []
        if let subtitle = item["subtitle"] as? [String: Any],
           let runs = subtitle["runs"] as? [[String: Any]] {
            for run in runs {
                if let name = run["text"] as? String { artists.append(Artist(name: name, id: nil)) }
            }
        }
        return Track(videoId: vid, title: title, artists: artists, album: nil,
                     thumbnails: thumbs, durationSeconds: extractDuration(from: item), isExplicit: false)
    }

    private func parseTrackFromGridItem(_ item: [String: Any]) -> Track? {
        let title = (item["title"] as? [String: Any]).flatMap { textFromRuns($0) } ?? ""
        guard !title.isEmpty else { return nil }
        let videoId = findVideoId(in: item)
        guard let vid = videoId else { return nil }
        let thumbs = extractThumbnails(from: item["thumbnail"] as? [String: Any])
        return Track(videoId: vid, title: title, artists: [], album: nil,
                     thumbnails: thumbs, durationSeconds: extractDuration(from: item), isExplicit: false)
    }
}

