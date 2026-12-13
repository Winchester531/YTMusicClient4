import Foundation
import WebKit

/// Runs YouTube Music API requests inside a hidden WKWebView.
///
/// The real website does its API calls from inside a browser (same origin, same session
/// cookies, real client headers). Plain background `URLSession` requests get served a
/// bot challenge ("Sign in to confirm you're not a bot"). Doing the calls from the
/// browser — exactly like the site does — passes that check.
final class BackgroundWebView: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    static let shared = BackgroundWebView()

    private let webView: WKWebView
    private var pending: [String: CheckedContinuation<[String: Any], Error>] = [:]
    private let lock = NSLock()
    private var isPageReady = false

    private override init() {
        super.init()
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.userContentController.add(self, name: "ytApi")
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.navigationDelegate = self
        // Off-screen: handles API traffic in the background without showing a UI.
        wv.alpha = 0
        self.webView = wv
        wv.load(URLRequest(url: URL(string: "https://music.youtube.com/")!))
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isPageReady = true
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "ytApi",
              let text = message.body as? String,
              let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let requestId = json["id"] as? String else { return }

        let continuation: CheckedContinuation<[String: Any], Error>? = lock.withLock {
            pending.removeValue(forKey: requestId)
        }
        guard let continuation = continuation else { return }

        if let err = json["error"] as? String {
            continuation.resume(throwing: YTMusicError.network(err))
            return
        }
        guard let rawBody = json["body"] as? String,
              let rawData = rawBody.data(using: .utf8) else {
            continuation.resume(throwing: YTMusicError.network("Empty response from web view"))
            return
        }
        let status = (json["status"] as? Int) ?? 0
        guard (200...299).contains(status) else {
            continuation.resume(throwing: YTMusicError.network("HTTP \(status)"))
            return
        }
        guard let result = try? JSONSerialization.jsonObject(with: rawData) as? [String: Any] else {
            continuation.resume(throwing: YTMusicError.network("Invalid JSON from web view"))
            return
        }
        continuation.resume(returning: result)
    }

    // MARK: - Request API

    /// POST to a YouTube Music endpoint from inside the web view (same context as the site).
    func fetchJSON(endpoint: String, body: [String: Any]) async throws -> [String: Any] {
        // Give the web view a bounded chance to load the page first.
        var attempts = 0
        while !isPageReady && attempts < 40 {
            try? await Task.sleep(nanoseconds: 250_000_000)
            attempts += 1
        }

        let requestId = UUID().uuidString
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        let bodyText = String(data: bodyData, encoding: .utf8) ?? "{}"
        // Escape for embedding inside a JS single-quoted string.
        let escaped = bodyText
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")

        let js = """
(function() {
  var requestId = "\(requestId)";
  var payload = '\(escaped)';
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
    body: payload
  }).then(function(r) {
    return r.text().then(function(t) {
      window.webkit.messageHandlers.ytApi.postMessage(JSON.stringify({id: requestId, status: r.status, body: t}));
    });
  }).catch(function(e) {
    window.webkit.messageHandlers.ytApi.postMessage(JSON.stringify({id: requestId, error: String(e)}));
  });
})();
"""

        return try await withCheckedThrowingContinuation { continuation in
            lock.withLock { pending[requestId] = continuation }
            webView.evaluateJavaScript(js, completionHandler: nil)
        }
    }
}
