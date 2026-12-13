import Foundation
import WebKit
import SwiftUI

/// Runs YouTube Music API requests inside a hidden WKWebView.
///
/// The real website does its API calls from inside a browser (same origin, same session
/// cookies, real client headers). Plain background URLSession requests get served a
/// bot challenge ("Sign in to confirm you're not a bot"). Doing the calls from the
/// browser — exactly like the site does — passes that check.
final class BackgroundWebView: NSObject {

    static let shared = BackgroundWebView()

    var webView: WKWebView

    private init() {
        super.init()
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.alpha = 0
        self.webView = wv
        wv.load(URLRequest(url: URL(string: "https://music.youtube.com/")!))
    }

    /// The underlying WKWebView (added to the view hierarchy by the caller).
    var view: WKWebView { webView }

    // MARK: - POST to a YouTube Music endpoint from inside the web view

    func fetchJSON(endpoint: String, body: [String: Any]) async throws -> [String: Any] {
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        let bodyText = String(data: bodyData, encoding: .utf8) ?? "{}"
        let escaped = bodyText
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")

        let js = """
(function() {
  return new Promise(function(resolve, reject) {
    fetch("https://music.youtube.com/youtubei/v1/\(endpoint)?prettyPrint=false", {
      method: "POST",
      credentials: "include",
      headers: {
        "Content-Type": "application/json",
        "Content-Encoding": "gzip",
        "X-Goog-Authuser": "0",
        "Referer": "https://music.youtube.com/",
        "Origin": "https://music.youtube.com"
      },
      body: '\(escaped)'
    }).then(function(r) {
      return r.text().then(function(t) {
        resolve(JSON.stringify({status: r.status, body: t}));
      });
    }).catch(function(e) {
      resolve(JSON.stringify({status: 0, body: "", error: String(e)}));
    });
  });
})();
"""

        let result: Any? = await withCheckedContinuation { continuation in
            Task { @MainActor in
                webView.evaluateJavaScript(js) { value, error in
                    continuation.resume(returning: value)
                }
            }
        }

        guard let result = result as? String,
              let data = result.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw YTMusicError.network("No response from web view")
        }

        if let err = json["error"] as? String {
            throw YTMusicError.network(err)
        }

        let status = (json["status"] as? Int) ?? 0
        guard (200...299).contains(status) else {
            throw YTMusicError.network("HTTP \(status)")
        }

        guard let rawBody = json["body"] as? String,
              let rawData = rawBody.data(using: .utf8) else {
            throw YTMusicError.network("Empty response from web view")
        }
        guard let parsed = try? JSONSerialization.jsonObject(with: rawData) as? [String: Any] else {
            throw YTMusicError.network("Invalid JSON from web view")
        }
        return parsed
    }
}

/// Hidden WKWebView added to the view hierarchy so the browser context stays alive.
struct BackgroundWebViewContainer: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        BackgroundWebView.shared.view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
