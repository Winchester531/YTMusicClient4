import Foundation
import Combine

/// Fetches the X-Goog-Visitor-Id from the music.youtube.com home page in the background.
/// YouTube Music requires this id on every request; without it, playback and library endpoints
/// return "requires sign-in" / HTTP 400 even with a valid cookie.
@MainActor
final class VisitorIdManager: ObservableObject {
    static let shared = VisitorIdManager()

    @Published private(set) var visitorId: String?

    private var lastFetch = Date.distantPast
    private let cacheInterval: TimeInterval = 60 * 60 // refresh hourly

    private init() {}

    /// Fetch a fresh visitorData (cached for an hour). Safe to call anytime.
    func refresh() async {
        guard Date().timeIntervalSince(lastFetch) > cacheInterval || visitorId == nil else { return }
        let url = URL(string: "https://music.youtube.com")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("https://music.youtube.com", forHTTPHeaderField: "Origin")
        request.setValue("https://music.youtube.com/", forHTTPHeaderField: "Referer")
        request.timeoutInterval = 20

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            guard let html = String(data: data, encoding: .utf8) else { return }
            // Extract VISITOR_DATA from the ytcfg.set({...}) payload.
            let regex = try? NSRegularExpression(pattern: "ytcfg\\.set\\s*\\(\\s*(\\{.+?\\})\\s*\\)\\s*;")
            guard let regex = regex else { return }
            let matches = regex.matches(in: html, range: NSRange(html.startIndex..., in: html))
            for m in matches {
                guard let range = Range(m.range(at: 1), in: html) else { continue }
                let jsonString = String(html[range])
                if let jsonData = jsonString.data(using: .utf8),
                   let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
                   let id = json["VISITOR_DATA"] as? String, !id.isEmpty {
                    visitorId = id
                    lastFetch = Date()
                    return
                }
            }
        } catch {
            // Non-fatal: keep any existing cached id.
        }
    }

    /// Force a refresh (e.g. after sign-in or when a request fails).
    func refreshForce() async {
        lastFetch = .distantPast
        await refresh()
    }
}
