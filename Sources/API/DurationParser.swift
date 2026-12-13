import Foundation

extension YTMusicAPI {

    /// Extract all thumbnails from a musicThumbnailRenderer-like dict as Thumbnail structs.
    func extractThumbnails(from node: Any?) -> [Thumbnail] {
        guard let dict = node as? [String: Any] else { return [] }
        var thumbs: [[String: Any]] = []
        if let arr = dict["thumbnails"] as? [[String: Any]] { thumbs = arr }
        else if let inner = dict["musicThumbnailRenderer"] as? [String: Any],
                let arr = (inner["thumbnail"] as? [String: Any])?["thumbnails"] as? [[String: Any]] { thumbs = arr }
        else if let found = findThumbnailArray(in: dict) { thumbs = found }

        return thumbs.compactMap { t in
            guard let urlStr = t["url"] as? String, !urlStr.isEmpty else { return nil }
            let w = (t["width"] as? Int) ?? 0
            let h = (t["height"] as? Int) ?? 0
            // Normalize protocol-relative URLs to absolute.
            let abs = urlFromString(urlStr)?.absoluteString ?? urlStr
            return Thumbnail(url: abs, width: w, height: h)
        }
    }

    /// Try to find a duration (in seconds) anywhere in the item. Looks for "durationSeconds" or text like "3:45".
    func extractDuration(from node: Any) -> Int? {
        if let dict = node as? [String: Any] {
            // Direct durationSeconds field (string or int).
            if let s = dict["durationSeconds"] as? String, let n = Int(s) { return n }
            if let n = dict["durationSeconds"] as? Int { return n }
            // Look for a run whose text looks like "m:ss" or "h:mm:ss".
            for (_, v) in dict {
                if let d = extractDuration(from: v) { return d }
            }
        } else if let arr = node as? [Any] {
            for v in arr {
                if let d = extractDuration(from: v) { return d }
            }
        }
        // Check text runs for "m:ss" pattern.
        if let dict = node as? [String: Any],
           let runs = dict["runs"] as? [[String: Any]] {
            for run in runs {
                if let text = run["text"] as? String {
                    if let secs = parseDurationText(text) { return secs }
                }
            }
        }
        return nil
    }

    /// Parse "m:ss" or "h:mm:ss" text into seconds.
    /// Internal (not private) so it is shared across all YTMusicAPI extensions.
    func parseDurationText(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Match patterns like 3:45 or 1:02:30
        let parts = trimmed.split(separator: ":").map { String($0) }
        guard !parts.isEmpty else { return nil }
        var total = 0
        for p in parts {
            guard let n = Int(p), n >= 0 && n < 100 else { return nil }
            total = total * 60 + n
        }
        // Sanity check: duration should be between 1s and 24h.
        guard total > 0 && total < 86400 else { return nil }
        return total
    }
}
