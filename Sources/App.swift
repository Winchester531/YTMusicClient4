import SwiftUI
import WebKit

/// The entire UI lives inside a WKWebView that loads music.youtube.com.
///
/// This is the most reliable way to avoid the "Sign in to confirm you're not a bot"
/// challenge: the real website does its API calls from inside a browser (same origin,
/// same session cookies, real client headers), so it passes the bot check.
struct WebViewApp: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        config.preferences.setValue(true, forKey: "allowUniversalAccessFromFileURLs")
        config.userContentController.add(context.coordinator, name: "app")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.scrollView.bounces = true
        webView.allowsBackForwardNavigationGestures = true

        // Load the real YouTube Music website.
        if let url = URL(string: "https://music.youtube.com/") {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator: NSObject, WKNavigationDelegate {
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            // Hide the navigation bar / chrome once the page loads.
            webView.evaluateJavaScript("document.documentElement.style.overflow='auto';", completionHandler: nil)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            // Allow all navigations (links, etc.) to stay inside the web view.
            decisionHandler(.allow)
        }
    }
}

@main
struct YAYTMApp: App {
    var body: some Scene {
        WindowGroup {
            WebViewApp()
                .ignoresSafeArea()
        }
    }
}
