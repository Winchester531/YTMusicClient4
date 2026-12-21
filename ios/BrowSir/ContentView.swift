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
    @State private var searchEngine = SearchEngine.load()
    @State private var showSettings = false
    @State private var isCompact = false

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
        .sheet(isPresented: $showSettings) { settingsSheet }
        .onAppear {
            isCompact = UIDevice.current.userInterfaceIdiom == .phone
            addressBarText = url
            if webView == nil {
                let wv = WKWebView(frame: .zero)
                webView = wv
                loadURL(url, in: wv)
            }
        }
    }

    var header: some View {
        HStack(spacing: isCompact ? 6 : 10) {
            Button(action: { webView?.goBack() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: isCompact ? 16 : 18, weight: .semibold))
                    .frame(width: isCompact ? 30 : 34, height: isCompact ? 30 : 34)
                    .background(theme.surface)
                    .clipShape(Circle())
            }
            .disabled(!canGoBack)
            .opacity(canGoBack ? 1 : 0.35)

            Button(action: { webView?.goForward() }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: isCompact ? 16 : 18, weight: .semibold))
                    .frame(width: isCompact ? 30 : 34, height: isCompact ? 30 : 34)
                    .background(theme.surface)
                    .clipShape(Circle())
            }
            .disabled(!canGoForward)
            .opacity(canGoForward ? 1 : 0.35)

            Button(action: { webView?.reload() }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: isCompact ? 14 : 16, weight: .semibold))
                    .frame(width: isCompact ? 30 : 34, height: isCompact ? 30 : 34)
                    .background(theme.surface)
                    .clipShape(Circle())
            }

            TextField("Search or enter URL", text: $addressBarText)
                .textFieldStyle(.plain)
                .font(.system(size: isCompact ? 12 : 14))
                .foregroundColor(.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(theme.surface)
                .cornerRadius(16)
                .onSubmit { submitAddressBar() }

            Button(action: { showSettings = true }) {
                Image(systemName: "ellipsis")
                    .font(.system(size: isCompact ? 14 : 16, weight: .semibold))
                    .frame(width: isCompact ? 30 : 34, height: isCompact ? 30 : 34)
                    .background(theme.surface)
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, isCompact ? 8 : 12)
        .padding(.vertical, isCompact ? 6 : 10)
        .background(theme.background)
    }

    var bottomBar: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases) { t in
                Button(action: { tab = t }) {
                    VStack(spacing: 2) {
                        Image(systemName: t.icon)
                            .font(.system(size: isCompact ? 15 : 18, weight: .medium))
                        if !isCompact {
                            Text(t.rawValue)
                                .font(.system(size: 9, weight: .medium))
                        }
                    }
                    .foregroundColor(tab == t ? theme.accent : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isCompact ? 5 : 8)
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

    func submitAddressBar() {
        let s = addressBarText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return }
        if s.contains("://") || (s.contains(".") && !s.contains(" ")) {
            loadURL(s, in: webView)
        } else {
            if let u = searchEngine.url(for: s) {
                wvLoad(u, in: webView)
                url = u.absoluteString
                addressBarText = s
            }
        }
    }

    func wvLoad(_ u: URL, in wv: WKWebView?) {
        guard let wv = wv else { return }
        wv.load(URLRequest(url: u))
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

    var settingsSheet: some View {
        NavigationView {
            List {
                Section("Search Engine") {
                    ForEach(SearchEngine.allCases) { engine in
                        Button(action: {
                            searchEngine = engine
                            engine.save()
                        }) {
                            HStack {
                                Image(systemName: engine.icon)
                                    .foregroundColor(theme.accent)
                                Text(engine.rawValue)
                                Spacer()
                                if searchEngine == engine {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(theme.accent)
                                }
                            }
                        }
                    }
                }
                Section("Ad Blocker") {
                    Toggle("Block ads", isOn: $adBlockEnabled)
                        .tint(theme.accent)
                        .onChange(of: adBlockEnabled, perform: { _ in AdBlocker.shared.enabled = adBlockEnabled })
                }
                Section("Repair") {
                    Button(action: repair) {
                        HStack {
                            Image(systemName: "wrench.and.screwdriver")
                                .foregroundColor(theme.accent)
                            Text("Repair & Reset")
                            Spacer()
                        }
                    }
                    Button(action: clearCache) {
                        HStack {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                            Text("Clear Cache")
                            Spacer()
                        }
                    }
                }
                Section("About") {
                    HStack {
                        Text("BrowSir")
                        Spacer()
                        Text("v1.0.0").foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Done") { showSettings = false }
                }
            }
        }
        .preferredColorScheme(theme.scheme)
    }

    func repair() {
        canGoBack = false
        canGoForward = false
        isLoading = false
        favicon = nil
        title = ""
        addressBarText = "https://duckduckgo.com"
        url = "https://duckduckgo.com"
        if let wv = webView {
            wv.load(URLRequest(url: URL(string: "https://duckduckgo.com")!))
        }
    }

    func clearCache() {
        if let wv = webView {
            let dataStore = wv.configuration.websiteDataStore
            dataStore.fetchDataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes()) { records in
                for record in records {
                    dataStore.removeData(ofTypes: [record.dataType], for: record.displayName, modifiedSince: Date.distantPast) { }
                }
            }
            wv.reload()
        }
    }
}

