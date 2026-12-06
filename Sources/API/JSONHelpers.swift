import Foundation

extension YTMusicAPI {

    // MARK: - Shared JSON helpers

    /// Recursively find the first "videoId" string anywhere in a nested structure.
    func findVideoId(in node: Any) -> String? {
        if let dict = node as? [String: Any] {
            if let vid = dict["videoId"] as? String, !vid.isEmpty { return vid }
            for (_, v) in dict {
                if let r = findVideoId(in: v) { return r }
            }
        } else if let arr = node as? [Any] {
            for v in arr {
                if let r = findVideoId(in: v) { return r }
            }
        }
        return nil
    }

    /// Extract the largest thumbnail URL from a musicThumbnailRenderer-like dict.
    func extractBestThumbnail(from node: Any?) -> URL? {
        guard let dict = node as? [String: Any] else { return nil }
        // Direct thumbnails array (e.g. videoRenderer).
        if let thumbs = dict["thumbnails"] as? [[String: Any]], !thumbs.isEmpty {
            let best = thumbs.max(by: { ($0["width"] as? Int ?? 0) < ($1["width"] as? Int ?? 0) })
            return urlFromString(best?["url"] as? String)
        }
        // musicThumbnailRenderer wrapper.
        if let inner = dict["musicThumbnailRenderer"] as? [String: Any] {
            if let thumbs = (inner["thumbnail"] as? [String: Any])?["thumbnails"] as? [[String: Any]], !thumbs.isEmpty {
                let best = thumbs.max(by: { ($0["width"] as? Int ?? 0) < ($1["width"] as? Int ?? 0) })
                return urlFromString(best?["url"] as? String)
            }
        }
        // Fallback: search nested.
        if let thumbs = findThumbnailArray(in: dict), !thumbs.isEmpty {
            let best = thumbs.max(by: { ($0["width"] as? Int ?? 0) < ($1["width"] as? Int ?? 0) })
            return urlFromString(best?["url"] as? String)
        }
        return nil
    }

    private func findThumbnailArray(in node: Any) -> [[String: Any]]? {
        if let dict = node as? [String: Any] {
            if let thumbs = dict["thumbnails"] as? [[String: Any]], !thumbs.isEmpty { return thumbs }
            for (_, v) in dict {
                if let r = findThumbnailArray(in: v) { return r }
            }
        } else if let arr = node as? [Any] {
            for v in arr {
                if let r = findThumbnailArray(in: v) { return r }
            }
        }
        return nil
    }

    /// Convert a possibly protocol-relative URL string to an absolute URL.
    func urlFromString(_ s: String?) -> URL? {
        guard let s = s, !s.isEmpty else { return nil }
        if s.hasPrefix("//") { return URL(string: "https:" + s) }
        return URL(string: s)
    }

    /// Join the text of all runs in a `{"runs": [...]}` dict.
    func textFromRuns(_ node: Any?) -> String? {
        guard let dict = node as? [String: Any] else { return nil }
        if let simple = dict["simpleText"] as? String, !simple.isEmpty { return simple }
        if let runs = dict["runs"] as? [[String: Any]] {
            let text = runs.compactMap { $0["text"] as? String }.joined()
            return text.isEmpty ? nil : text
        }
        if let content = dict["content"] as? [String: Any], let t = textFromRuns(content) { return t }
        return nil
    }
}
