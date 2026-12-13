import Foundation

/// Errors thrown by the YouTube Music API layer.
enum YTMusicError: LocalizedError {
    case network(String)
    case invalidResponse(String)
    case loginRequired
    case noStreamsAvailable
    case decodingFailed(String)

    var errorDescription: String? {
        switch self {
        case .network(let msg): return "Network error: \(msg)"
        case .invalidResponse(let msg): return "Invalid response: \(msg)"
        case .loginRequired: return "YouTube requires sign-in to play this track. Try again later or check your connection."
        case .noStreamsAvailable: return "No audio stream available for this track."
        case .decodingFailed(let msg): return "Could not parse response: \(msg)"
        }
    }
}

/// A minimal, dependency-free client for the YouTube Music Innertube API.
final class YTMusicAPI {
    static let shared = YTMusicAPI()

    private init() {}

    // MARK: - Configuration

    private let clientName = "WEB_REMIX"
    // A recent, known-good WEB_REMIX client version. YouTube rotates these periodically;
    // a stale/invalid version causes the player endpoint to return no usable streams.
    // Keep in sync with ytmusicapi's default (currently ~1.20251001.01.00).
    private var clientVersion: String {
        // ytmusicapi uses a date-based version (e.g. 1.20251013.01.00); a stale fixed one
        // makes YouTube reject the player endpoint with "requires sign-in".
        let date = ISO8601DateFormatter().string(from: Date()).prefix(10).replacingOccurrences(of: "-", with: "")
        return "1.\(date).01.00"
    }

    private var baseHeaders: [String: String] {
        var headers: [String: String] = [
            "Content-Type": "application/json",
            "Accept": "*/*",
            "Accept-Encoding": "gzip, deflate",
            "User-Agent": (
                "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) " +
                "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
            ),
            "Origin": "https://music.youtube.com",
            "X-YouTube-Client-Name": "67",
            "X-YouTube-Client-Version": clientVersion,
        ]
        // Attach auth headers when the user is signed in (required for playback + library).
        let auth = AuthManager.shared
        if let cookie = auth.cookieHeaderValue {
            headers["Cookie"] = cookie
            // x-goog-authuser=0 tells YouTube Music to use the authenticated session.
            // Without this header, library endpoints return "requires sign-in" even with a valid cookie.
            headers["X-Goog-Authuser"] = "0"
        }
        if let authorization = auth.authorizationHeader() {
            headers["Authorization"] = authorization
        }
        if let visitorId = VisitorIdManager.shared.visitorId {
            headers["X-Goog-Visitor-Id"] = visitorId
        }
        return headers
    }

    private func contextBody(extra: [String: Any] = [:]) -> [String: Any] {
        var body: [String: Any] = [
            "context": [
                "client": [
                    "clientName": clientName,
                    "clientVersion": clientVersion,
                    "hl": "en",
                    "gl": "US",
                ] as [String: Any],
                "user": [:] as [String: Any],
            ] as [String: Any],
        ]
        for (k, v) in extra { body[k] = v }
        return body
    }

    // MARK: - Low-level request helper

    private func post(_ endpoint: String, body: [String: Any]) async throws -> [String: Any] {
        // Ensure we have a fresh visitor id before hitting the API (YouTube rejects requests without it).
        await VisitorIdManager.shared.refresh()
        let url = URL(string: "https://music.youtube.com/youtubei/v1/\(endpoint)?prettyPrint=false")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        for (k, v) in baseHeaders { request.setValue(v, forHTTPHeaderField: k) }
        request.setValue("https://music.youtube.com/", forHTTPHeaderField: "Referer")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 30

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw YTMusicError.network("No HTTP response")
        }
        guard (200...299).contains(http.statusCode) else {
            if http.statusCode == 400 || http.statusCode == 401 || http.statusCode == 403 {
                await VisitorIdManager.shared.refreshForce()
                var retry = URLRequest(url: url)
                retry.httpMethod = "POST"
                for (k, v) in baseHeaders { retry.setValue(v, forHTTPHeaderField: k) }
                retry.setValue("https://music.youtube.com/", forHTTPHeaderField: "Referer")
                retry.httpBody = try JSONSerialization.data(withJSONObject: body)
                retry.timeoutInterval = 30
                let (retryData, retryResponse) = try await URLSession.shared.data(for: retry)
                if let retryHTTP = retryResponse as? HTTPURLResponse, (200...299).contains(retryHTTP.statusCode) {
                    let json = try JSONSerialization.jsonObject(with: retryData, options: []) as? [String: Any] ?? [:]
                    return json
                }
            }
            let bodySnippet = String(data: data, encoding: .utf8).map { String($0.prefix(400)) } ?? ""
            throw YTMusicError.network("HTTP \(http.statusCode): \(bodySnippet)")
        }
        let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] ?? [:]
        return json
    }

    // MARK: - Search

    /// Search YouTube Music and return parsed results (songs/videos first).
    func search(query: String, limit: Int = 20) async throws -> [SearchResult] {
        let body = contextBody(extra: ["query": query])
        let json = try await post("search", body: body)
        return parseSearchResults(json, limit: limit)
    }

    // MARK: - Watch playlist (queue + metadata for a track)

    /// Get the watch-playlist (the queue shown when you press play on a track).
    func getWatchPlaylist(videoId: String, limit: Int = 25) async throws -> [Track] {
        let body = contextBody(extra: [
            "videoId": videoId,
            "enablePersistentPlaylistPanel": true,
            "isAudioOnly": true,
            "tunerSettingValue": "AUTOMIX_SETTING_NORMAL",
        ])
        let json = try await post("next", body: body)
        return parseWatchPlaylistTracks(json, limit: limit)
    }

    // MARK: - Streaming (player endpoint)

    /// Fetch the best audio stream URL for a track. Returns nil if YouTube requires sign-in
    /// or no streams are available.
    func getStreamURL(videoId: String) async throws -> URL? {
        var body = contextBody(extra: [
            "videoId": videoId,
        ])
        var json = try await post("player", body: body)

        // PoToken: YouTube requires a Proof of Origin Token for stream URLs.
        // The player response embeds a JS challenge; we run it in JavaScriptCore to get the token,
        // then retry the player request with the token attached.
        if let poToken = PoTokenManager.shared.poToken(from: json) {
            if var context = body["context"] as? [String: Any],
               var client = context["client"] as? [String: Any] {
                client["poToken"] = poToken
                context["client"] = client
                body["context"] = context
                json = try await post("player", body: body)
            }
        }

        // Check playability status. If it's clearly unplayable (e.g. LOGIN_REQUIRED with no
        // streamingData), throw so the caller can surface a clear message. Otherwise fall through
        // and try to extract streams — YouTube sometimes returns a non-OK status but still includes
        // usable adaptiveFormats (e.g. UNPLAYABLE_IN_EMBED with audio available).
        let playability = json["playabilityStatus"] as? [String: Any]
        let status = playability?["status"] as? String
        let reason = playability?["reason"] as? String
        let debug = [status, reason].compactMap { $0 }.joined(separator: " — ")

        // If there is no streamingData, a LOGIN_REQUIRED status means the session is dead.
        guard let streaming = json["streamingData"] as? [String: Any] else {
            if status == "LOGIN_REQUIRED" || status == "AGE_VERIFICATION_REQUIRED" {
                throw YTMusicError.network("\(debug.isEmpty ? "Sign-in required" : debug)")
            }
            return nil
        }
        let formats = (streaming["adaptiveFormats"] as? [[String: Any]]) ?? []
        var best: (url: String, bitrate: Int)? = nil
        for fmt in formats {
            let mime = (fmt["mimeType"] as? String) ?? ""
            guard mime.hasPrefix("audio/") else { continue }
            guard let urlStr = fmt["url"] as? String, !urlStr.isEmpty else { continue }
            let bitrate = (fmt["bitrate"] as? Int) ?? 0
            if best == nil || bitrate > best!.bitrate {
                best = (url: urlStr, bitrate: bitrate)
            }
        }
        // Fall back to the plain "audio" formats in streamingData (non-adaptive) if present.
        if best == nil, let urls = streaming["formats"] as? [[String: Any]] {
            for fmt in urls {
                let mime = (fmt["mimeType"] as? String) ?? ""
                guard mime.hasPrefix("audio/") else { continue }
                guard let urlStr = fmt["url"] as? String, !urlStr.isEmpty else { continue }
                return URL(string: urlStr)
            }
        }
        if let b = best { return URL(string: b.url) }
        for key in ["hlsManifestUrl", "dashManifestUrl"] {
            if let urlStr = streaming[key] as? String, !urlStr.isEmpty {
                return URL(string: urlStr)
            }
        }
        if status == "LOGIN_REQUIRED" || status == "AGE_VERIFICATION_REQUIRED" {
            throw YTMusicError.network("\(debug.isEmpty ? "Sign-in required" : debug)")
        }
        return nil
    }

    // MARK: - Library (requires sign-in)

    /// Fetch the user's liked songs (the "Liked Songs" playlist, LM).
    func getLikedSongs(limit: Int = 50) async throws -> [Track] {
        // LM is the canonical playlist (playlist?list=LM); fall back to VLLM if it errors.
        do {
            let body = contextBody(extra: ["browseId": "LM"])
            let json = try await post("browse", body: body)
            return parseLibrarySongs(json, limit: limit)
        } catch {
            let body = contextBody(extra: ["browseId": "VLLM"])
            let json = try await post("browse", body: body)
            return parseLibrarySongs(json, limit: limit)
        }
    }

    /// Fetch the user's library albums.
    func getLibraryAlbums(limit: Int = 50) async throws -> [LibraryAlbum] {
        let body = contextBody(extra: ["browseId": "FEmusic_liked_albums"])
        let json = try await post("browse", body: body)
        return parseLibraryAlbums(json, limit: limit)
    }

    /// Fetch the user's library playlists (the "Playlists" tab in Your Library).
    func getLibraryPlaylists(limit: Int = 50) async throws -> [LibraryPlaylist] {
        let body = contextBody(extra: ["browseId": "FEmusic_liked_playlists"])
        let json = try await post("browse", body: body)
        return parseLibraryPlaylists(json, limit: limit)
    }

    /// Fetch the user's library artists (the "Artists" tab in Your Library).
    func getLibraryArtists(limit: Int = 50) async throws -> [LibraryArtist] {
        let body = contextBody(extra: ["browseId": "FEmusic_liked_artists"])
        let json = try await post("browse", body: body)
        return parseLibraryArtists(json, limit: limit)
    }

    // MARK: - Listen again (listening history)

    /// Fetch the user's listening history from music.youtube.com/listen_again.
    func getListenAgain(limit: Int = 30) async throws -> [Track] {
        let body = contextBody(extra: ["browseId": "FEmusic_history"])
        let json = try await post("browse", body: body)
        return parseLibrarySongs(json, limit: limit)
    }
}

