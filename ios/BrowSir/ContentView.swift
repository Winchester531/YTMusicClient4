import SwiftUI
import WebKit
import UIKit

struct ContentView: View {
    @EnvironmentObject var theme: ThemeManager
    @EnvironmentObject var downloads: DownloadManager
    @StateObject private var scanner = LocalNetworkScanner()
    @StateObject private var subdomain = SubdomainSearcher()

    @State private var url = "https://duckduckgo.com"
    @State private var title = ""
    @State private var favicon: UIImage?
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var isLoading = false
    @State private var addressBarText = ""
    @State private var tab: Tab = .browser
    @State private var adBlockEnabled = AdBlocker.shared.enabled
    @State private var subdomainInput = ""
    @State private var webView: WKWebView?

    enum Tab: String, CaseIterable, Identifiable {
        case browser = "Browser"
        case downloads = "Downloads"
        case network = "Network"
        case subdomain = "Subdomains"
        case themes = "Themes"
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .browser: return "globe"
            case .downloads: return "arrow.down.circle"
            case .network: return "network"
            case .subdomain: return "magnifyingglass"
            case .themes: return "paintbrush"
            }
        }
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Divider().background(theme.accent.opacity(0.3))
                TabView(selection: $tab) {
                    browserTab.tag(Tab.browser)
                    downloadsTab.tag(Tab.downloads)
                    networkTab.tag(Tab.network)
                    subdomainTab.tag(Tab.subdomain)
                    themesTab.tag(Tab.themes)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: tab)
                bottomBar
            }
        }
        .preferredColorScheme(theme.scheme)
        .onAppear {
            addressBarText = url
            if webView == nil {
                let wv = WKWebView(frame: .zero)
                webView = wv
                loadURL(url, in: wv)
            }
        }
    }

    var header: some View {
        HStack(spacing: 8) {
            Button(action: { webView?.goBack() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 32, height: 32)
                    .background(theme.surface)
                    .clipShape(Circle())
            }
            .disabled(!canGoBack)
            .opacity(canGoBack ? 1 : 0.35)

            Button(action: { webView?.goForward() }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 32, height: 32)
                    .background(theme.surface)
                    .clipShape(Circle())
            }
            .disabled(!canGoForward)
            .opacity(canGoForward ? 1 : 0.35)

            Button(action: { webView?.reload() }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 32, height: 32)
                    .background(theme.surface)
                    .clipShape(Circle())
            }

            TextField("Search or enter URL", text: $addressBarText)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundColor(.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(theme.surface)
                .cornerRadius(16)
                .onSubmit { loadURL(addressBarText, in: webView) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(theme.background)
    }

    var bottomBar: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases) { t in
                Button(action: { tab = t }) {
                    VStack(spacing: 2) {
                        Image(systemName: t.icon)
                            .font(.system(size: 16, weight: .medium))
                        Text(t.rawValue)
                            .font(.system(size: 8, weight: .medium))
                    }
                    .foregroundColor(tab == t ? theme.accent : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
            }
        }
        .background(theme.surface)
        .overlay(Divider(), alignment: .top)
    }

    var browserTab: some View {
        ZStack {
            if let wv = webView {
                BrowserView(url: $url, title: $title, favicon: $favicon, canGoBack: $canGoBack, canGoForward: $canGoForward, isLoading: $isLoading)
                    .environmentObject(theme)
            }
            if isLoading {
                ProgressView()
                    .tint(theme.accent)
                    .scaleEffect(0.8)
            }
        }
        .background(theme.background)
    }

    func loadURL(_ s: String, in wv: WKWebView?) {
        guard let wv = wv else { return }
        var str = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if !str.contains("://") { str = "https://" + str }
        guard let u = URL(string: str) else { return }
        wv.load(URLRequest(url: u))
        url = str
        addressBarText = str
    }
}
