import SwiftUI
import WebKit

/// Mandatory Google sign-in via the YouTube Music website (music.youtube.com) in an in-app window.
///
/// The user signs in with their Google account on the site itself; once a SAPISID cookie
/// appears in the shared web view data store, we extract all cookies for music.youtube.com
/// and hand them to `AuthManager` so every API request is authenticated.
/// This view is shown as a full-screen gate — the app does not work without it.
struct YouTubeMusicAuthView: View {
    @EnvironmentObject var auth: AuthManager

    /// Google sign-in URL that continues to music.youtube.com after sign-in (same pattern OpenTune uses).
    private let signInURL = URL(string: "https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Fmusic.youtube.com")!

    @State private var isLoading = true
    @State private var signedInDetected = false
    @State private var pollTask: Task<Void, Never>?
    @State private var reloadToken = 0

    /// How long to wait for the sign-in cookies before giving up (~2 minutes).
    private let maxPollAttempts = 80

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottom) {
                WebViewRepresentable(url: signInURL, reloadToken: reloadToken, onFinishLoading: {
                    isLoading = false
                })
                    .ignoresSafeArea()

                if isLoading && !signedInDetected {
                    ProgressView("Loading Google sign-in…")
                        .padding()
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemBackground).opacity(0.9)))
                        .shadow(radius: 4)
                        .padding(.bottom, 24)
                }

                if signedInDetected {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.largeTitle)
                            .foregroundColor(.green)
                        Text("Signed in with Google")
                            .font(.headline)
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemBackground).opacity(0.95)))
                    .shadow(radius: 4)
                    .padding(.bottom, 24)
                } else {
                    VStack(spacing: 6) {
                        Text("Sign in with your Google account on the site to continue")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Button {
                            reloadToken += 1
                            isLoading = true
                        } label: {
                            Label("Reload sign-in page", systemImage: "arrow.clockwise")
                                .font(.caption)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemBackground).opacity(0.9)))
                    .shadow(radius: 4)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Sign in with Google")
        }
        .onAppear { startPollingCookies() }
        .onDisappear { pollTask?.cancel() }
    }

    // MARK: - Cookie polling (detects when the user finishes Google sign-in)

    private func startPollingCookies() {
        pollTask = Task { @MainActor in
            for _ in 0..<maxPollAttempts {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                if Task.isCancelled { return }
                guard let header = await currentCookieHeader() else { continue }
                do {
                    try auth.signIn(cookieHeader: header)
                    signedInDetected = true
                    // Refresh the background visitor id so signed-in requests work immediately.
                    Task { await VisitorIdManager.shared.refreshForce() }
                    // Brief success state, then the parent (ContentView) reacts to
                    // auth.isLoggedIn becoming true and swaps in the main app automatically.
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    return
                } catch {
                    // Keep polling — the user may still be completing sign-in on the site.
                }
            }
        }
    }

    /// Build a Cookie header from the shared web view data store, or nil if sign-in hasn't happened yet.
    private func currentCookieHeader() async -> String? {
        await withCheckedContinuation { continuation in
            WKWebsiteDataStore.default().httpCookieStore.getAllCookies { cookies in
                let relevant = cookies.filter { cookie in
                    let domain = cookie.domain ?? ""
                    return domain.contains("music.youtube.com") || domain.contains("google.com")
                }
                // Require at least one SAPISID-ish cookie to consider sign-in complete.
                let sapisidNames: Set<String> = ["__Secure-3PAPISID", "SAPISID", "__Host-3PAPISID"]
                let hasSapisid = relevant.contains { cookie in
                    sapisidNames.contains(cookie.name)
                }
                guard hasSapisid else { continuation.resume(returning: nil); return }
                let header = relevant.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
                continuation.resume(returning: header)
            }
        }
    }
}

// MARK: - WKWebView wrapper (UIViewRepresentable)

struct WebViewRepresentable: UIViewRepresentable {
    let url: URL
    var reloadToken: Int = 0
    var onFinishLoading: () -> Void = {}

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Use the shared data store so cookies are readable via WKWebsiteDataStore.default().
        config.websiteDataStore = .default()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = context.coordinator
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // Reload when the reload token changes (user tapped "Reload sign-in page").
        if let lastToken = context.coordinator.lastReloadToken, lastToken != reloadToken {
            uiView.load(URLRequest(url: url))
        }
        context.coordinator.lastReloadToken = reloadToken
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFinishLoading: onFinishLoading) }

    class Coordinator: NSObject, WKNavigationDelegate {
        let onFinishLoading: () -> Void
        var lastReloadToken: Int? = nil
        init(onFinishLoading: @escaping () -> Void) { self.onFinishLoading = onFinishLoading }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onFinishLoading()
        }

        /// Handle target=_blank / new-window requests by loading them in the same window.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }
}
