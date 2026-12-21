import SwiftUI
import Foundation

enum SearchEngine: String, CaseIterable, Identifiable {
    case google = "Google"
    case duckduckgo = "DuckDuckGo"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .google: return "g.circle"
        case .duckduckgo: return "duck"
        }
    }

    func url(for query: String) -> URL? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return nil }
        switch self {
        case .google:
            var comps = URLComponents(string: "https://www.google.com/search")
            comps?.queryItems = [URLQueryItem(name: "q", value: q)]
            return comps?.url
        case .duckduckgo:
            var comps = URLComponents(string: "https://duckduckgo.com/?q=")
            comps?.queryItems = [URLQueryItem(name: "q", value: q)]
            return comps?.url
        }
    }

    static func load() -> SearchEngine {
        let raw = UserDefaults.standard.string(forKey: "searchEngine") ?? SearchEngine.duckduckgo.rawValue
        return SearchEngine(rawValue: raw) ?? .duckduckgo
    }

    func save() {
        UserDefaults.standard.set(rawValue, forKey: "searchEngine")
    }
}
