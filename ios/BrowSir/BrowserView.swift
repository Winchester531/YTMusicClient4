import SwiftUI
import WebKit

struct BrowserView: UIViewRepresentable {
    @Binding var url: String
    @Binding var title: String
    @Binding var favicon: UIImage?
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    @Binding var isLoading: Bool
    @EnvironmentObject var theme: ThemeManager

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.allowsLinkPreview = false
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.isUserInteractionEnabled = true
        // Enable modern web features
        let script = WKUserScript(source: """
            // Modern web feature shims
            if (!window.matchMedia) { window.matchMedia = function(){ return {matches:false, addListener:function(){}, removeListener:function(){}}; }; }
            """, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        config.userContentController.addUserScript(script)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        // no-op
    }

    func load(_ urlString: String, in webView: WKWebView) {
        var s = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.contains("://") { s = "https://" + s }
        guard let url = URL(string: s) else { return }
        webView.load(URLRequest(url: url))
    }

    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: BrowserView
        init(_ parent: BrowserView) { self.parent = parent }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let url = navigationAction.request.url, AdBlocker.shared.isBlocked(url) {
                decisionHandler(.cancel)
            } else {
                decisionHandler(.allow)
            }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async { self.parent.isLoading = true }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.title = webView.title ?? ""
                self.parent.url = webView.url?.absoluteString ?? self.parent.url
                self.parent.canGoBack = webView.canGoBack
                self.parent.canGoForward = webView.canGoForward
                self.loadFavicon(webView: webView)
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async { self.parent.isLoading = false }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async { self.parent.isLoading = false }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let url = navigationAction.request.url, AdBlocker.shared.isBlocked(url) {
                decisionHandler(.cancel)
            } else {
                decisionHandler(.allow)
            }
        }

        func loadFavicon(webView: WKWebView) {
            webView.evaluateJavaScript("document.querySelector('link[rel~=\"icon\"]')?.href") { [weak self] result, _ in
                guard let self = self, let urlString = result as? String, let url = URL(string: urlString) else { return }
                let base = webView.url?.absoluteString ?? ""
                if let baseURL = URL(string: base), let resolved = URL(string: urlString, relativeTo: baseURL) {
                    URLSession.shared.dataTask(with: resolved) { data, _, _ in
                        guard let data = data, let img = UIImage(data: data) else { return }
                        DispatchQueue.main.async { self.parent.favicon = img }
                    }.resume()
                }
            }
        }
    }
}
