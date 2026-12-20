import Foundation
import WebKit

final class AdBlocker: NSObject, WKNavigationDelegate {
    static let shared = AdBlocker()

    // Ad-ish URL patterns (domain/path fragments)
    private let blockedPatterns: [String] = [
        "doubleclick", "googlesyndication", "googleadservices", "adservice",
        "adnxs", "adsystem", "adsafeprotected", "criteo", "taboola", "outbrain",
        "popads", "propellerads", "adroll", "rubicon", "pubmatic", "openx",
        "ads.", "/ads/", "/ad/", "banner", "advertisement", "adsbygoogle",
        "amazon-adsystem", "media.net", "revcontent", "mgid", "yieldmo"
    ]

    var enabled: Bool = true {
        didSet { UserDefaults.standard.set(enabled, forKey: "adblock") }
    }

    override init() {
        super.init()
        self.enabled = UserDefaults.standard.object(forKey: "adblock") as? Bool ?? true
    }

    func isBlocked(_ url: URL) -> Bool {
        guard enabled else { return false }
        let s = url.absoluteString.lowercased()
        return blockedPatterns.contains { s.contains($0) }
    }

    func navigation(_ navigation: WKNavigation!, didStartProvisionalNavigation navigation2: WKNavigation!) {
        // no-op, blocking handled in decidePolicy
    }
}

final class AdBlockingScript: NSObject, WKScriptMessageHandler {
    static let shared = AdBlockingScript()
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {}
}

// WKNavigationDelegate helper used by BrowserView
final class AdBlockDelegate: NSObject, WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url, AdBlocker.shared.isBlocked(url) {
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }
}
