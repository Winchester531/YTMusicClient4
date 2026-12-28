import SwiftUI
import WebKit

struct ContentView: View {
    @EnvironmentObject var theme: ThemeManager
    @EnvironmentObject var downloads: DownloadManager
    @StateObject var scanner = LocalNetworkScanner()
    @StateObject var subdomain = SubdomainSearcher()
    @StateObject var portChecker = PortChecker()
    @State var subdomainInput = ""
    @State var url = "https://duckduckgo.com"
    @State var addressBarText = ""
    @State var webView: WKWebView?
    @State var tab: Tab = .browser
    @State var adBlockEnabled = AdBlocker.shared.enabled
    @State var canGoBack = false
    @State var canGoForward = false
    @State var isLoading = false
    @State var progress = 0.0
    @State var showMenu = false
    @State var showSettings = false
    @State var activeTab: Tab = .browser
    @State var searchEngine = SearchEngine.load()

    enum Tab: String, CaseIterable {
        case browser, downloads, network, subdomains, themes, ports, bot, settings
        var title: String {
            switch self {
            case .browser: return "Browser"
            case .downloads: return "Downloads"
            case .network: return "Network"
            case .subdomains: return "Subdomains"
            case .themes: return "Themes"
            case .ports: return "Ports"
            case .bot: return "Bot"
            case .settings: return "Settings"
            }
        }
        var icon: String {
            switch self {
            case .browser: return "safari"
            case .downloads: return "arrow.down.circle"
            case .network: return "wifi"
            case .subdomains: return "globe"
            case .themes: return "paintbrush"
            case .ports: return "network"
            case .bot: return "terminal"
            case .settings: return "gearshape"
            }
        }
    }

    var isCompact: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar
                HStack(spacing: 6) {
                    Button(action: { webView?.goBack() }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: isCompact ? 14 : 16, weight: .semibold))
                            .frame(width: isCompact ? 30 : 36, height: isCompact ? 30 : 36)
                            .background(Color.white.opacity(0.08))
                            .foregroundColor(canGoBack ? .primary : .secondary)
                            .cornerRadius(8)
                    }
                    .disabled(!canGoBack)

                    Button(action: { webView?.goForward() }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: isCompact ? 14 : 16, weight: .semibold))
                            .frame(width: isCompact ? 30 : 36, height: isCompact ? 30 : 36)
                            .background(Color.white.opacity(0.08))
                            .foregroundColor(canGoForward ? .primary : .secondary)
                            .cornerRadius(8)
                    }
                    .disabled(!canGoForward)

                    Button(action: { webView?.reload() }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: isCompact ? 13 : 15, weight: .semibold))
                            .frame(width: isCompact ? 30 : 36, height: isCompact ? 30 : 36)
                            .background(Color.white.opacity(0.08))
                            .foregroundColor(.primary)
                            .cornerRadius(8)
                    }

                    // Address bar
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9))
                            .foregroundColor(.green)
                        TextField("Search or enter address", text: $addressBarText)
                            .font(.system(size: isCompact ? 12 : 14))
                            .foregroundColor(.primary)
                            .onSubmit { loadURL(addressBarText, in: webView) }
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                            .textFieldStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: isCompact ? 32 : 38)
                    .background(Color.white.opacity(0.10))
                    .cornerRadius(10)

                    // Three-dot menu
                    Menu {
                        ForEach(Tab.allCases.filter { $0 != .browser }, id: \.self) { t in
                            Button(action: { activeTab = t }) {
                                Label(t.title, systemImage: t.icon)
                            }
                        }
                        Divider()
                        Button(action: { showSettings = true }) {
                            Label("Settings", systemImage: "gearshape")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: isCompact ? 16 : 18, weight: .semibold))
                            .frame(width: isCompact ? 30 : 36, height: isCompact ? 30 : 36)
                            .background(theme.accent)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }
                }
                .padding(.horizontal, isCompact ? 6 : 10)
                .padding(.vertical, isCompact ? 6 : 8)
                .background(theme.background)

                // Progress bar
                if isLoading {
                    GeometryReader { geo in
                        Rectangle()
                            .fill(theme.accent)
                            .frame(width: geo.size.width * progress)
                    }
                    .frame(height: 2)
                }

                // Browser
                BrowserView(
                    url: $url,
                    canGoBack: $canGoBack,
                    canGoForward: $canGoForward,
                    isLoading: $isLoading,
                    progress: $progress,
                    adBlockEnabled: adBlockEnabled,
                    webViewRef: $webView
                )
                .onAppear {
addressBarText = url
}
                .onChange(of: url, perform: { newURL in
                    addressBarText = newURL
                })
            }

            // Full-screen tab overlay
            if activeTab != .browser {
                VStack(spacing: 0) {
                    HStack {
                        Button(action: { activeTab = .browser }) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 16, weight: .semibold))
                                .frame(width: 32, height: 32)
                                .background(Color.white.opacity(0.10))
                                .foregroundColor(.primary)
                                .cornerRadius(8)
                        }
                        Text(activeTab.title)
                            .font(.system(size: 16, weight: .semibold))
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(theme.background)

                    if activeTab == .downloads { downloadsTab }
                    else if activeTab == .network { networkTab }
                    else if activeTab == .subdomains { subdomainTab }
                    else if activeTab == .themes { themesTab }
                    else if activeTab == .ports { portsTab }
                    else if activeTab == .bot { BotTab() }
                }
                .background(theme.background)
            }
        }
        .preferredColorScheme(theme.scheme)
        .sheet(isPresented: $showSettings) {
            settingsSheet
        }
        .onAppear {
            AdBlocker.shared.enabled = adBlockEnabled
        }
        .onChange(of: adBlockEnabled, perform: { _ in AdBlocker.shared.enabled = adBlockEnabled })
    }

    func loadURL(_ text: String, in webView: WKWebView?) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let looksLikeURL = trimmed.contains(".") && !trimmed.contains(" ") && !trimmed.contains("/") || trimmed.hasPrefix("http")
        if looksLikeURL {
            let withScheme = trimmed.hasPrefix("http") ? trimmed : "https://" + trimmed
            if let u = URL(string: withScheme) {
                self.url = withScheme
                addressBarText = withScheme
                webView?.load(URLRequest(url: u))
            }
        } else {
            if let u = searchEngine.url(for: trimmed) {
                self.url = u.absoluteString
                addressBarText = u.absoluteString
                webView?.load(URLRequest(url: u))
            }
        }
    }

    var settingsSheet: some View {
        NavigationView {
            List {
                Section("Search Engine") {
                    Picker("Engine", selection: $searchEngine) {
                        ForEach(SearchEngine.allCases) { e in
                            Label(e.rawValue, systemImage: e.icon).tag(e)
                        }
                    }
                    .onChange(of: searchEngine, perform: { _ in searchEngine.save() })
                }
                Section("Ad Blocker") {
                    Toggle("Block ads", isOn: $adBlockEnabled)
                        .tint(theme.accent)
                }
                Section("Maintenance") {
                    Button(action: { repair() }) {
                        Label("Repair & Reset", systemImage: "wrench.and.screwdriver")
                    }
                    Button(action: { clearCache() }) {
                        Label("Clear Cache", systemImage: "trash")
                    }
                }
                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0").foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Build")
                        Spacer()
                        Text("BrowSir").foregroundColor(.secondary)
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
        adBlockEnabled = true
        AdBlocker.shared.enabled = true
        searchEngine = .duckduckgo
        searchEngine.save()
        theme.current = .dark
        url = "https://duckduckgo.com"
        addressBarText = url
        if let u = URL(string: url) { webView?.load(URLRequest(url: u)) }
        showSettings = false
    }

    func clearCache() {
        let dataStore = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        dataStore.removeData(ofTypes: types, modifiedSince: Date.distantPast) { }
        showSettings = false
    }
}







