import SwiftUI

extension ContentView {
    var subdomainTab: some View {
        NavigationView {
            VStack(spacing: 10) {
                HStack {
                    TextField("example.com", text: $subdomainInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13))
                        .onSubmit { subdomain.search(domain: subdomainInput) }
                    Button(action: { subdomain.search(domain: subdomainInput) }) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(width: 36, height: 36)
                            .background(theme.accent)
                            .foregroundColor(.white)
                            .clipShape(Circle())
                    }
                    .disabled(subdomain.isSearching)
                }
                if subdomain.isSearching {
                    ProgressView().tint(theme.accent)
                }
                List(subdomain.results, id: \.self) { host in
                    HStack {
                        Image(systemName: "globe")
                            .foregroundColor(theme.accent)
                        Text(host)
                            .font(.system(size: 12, design: .monospaced))
                            .lineLimit(1)
                        Spacer()
                        Button(action: { url = "https://" + host; addressBarText = url; loadURL(url, in: webView); activeTab = .browser }) {
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12))
                                .foregroundColor(theme.accent)
                        }
                    }
                }
                .listStyle(.plain)
                if let err = subdomain.error {
                    Text(err).foregroundColor(.red).font(.system(size: 11))
                }
            }
            .padding(10)
            .navigationTitle("Subdomains")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(theme.scheme)
    }

    var themesTab: some View {
        NavigationView {
            List {
                ForEach(Theme.allCases) { t in
                    Button(action: { theme.current = t }) {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(t.background)
                                .frame(width: 44, height: 44)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.accent, lineWidth: 2))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.rawValue)
                                    .font(.system(size: 14, weight: .semibold))
                                Text(t == theme.current ? "Active" : "Tap to apply")
                                    .font(.system(size: 10))
                                    .foregroundColor(t == theme.current ? theme.accent : .secondary)
                            }
                            Spacer()
                            if t == theme.current {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(theme.accent)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
                Section("Ad Blocker") {
                    Toggle("Block ads", isOn: $adBlockEnabled)
                        .tint(theme.accent)
                        .onChange(of: adBlockEnabled, perform: { _ in AdBlocker.shared.enabled = adBlockEnabled })
                }
            }
            .navigationTitle("Themes")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(theme.scheme)
    }
}


extension ContentView {
    var portsTab: some View {
        NavigationView {
            VStack(spacing: 10) {
                HStack {
                    TextField("Host (e.g. 192.168.1.1)", text: $portChecker.host)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .onSubmit { portChecker.check(host: portChecker.host) }
                    Button(action: { portChecker.check(host: portChecker.host) }) {
                        Image(systemName: "network")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(width: 36, height: 36)
                            .background(theme.accent)
                            .foregroundColor(.white)
                            .clipShape(Circle())
                    }
                    .disabled(portChecker.isChecking)
                }
                if let err = portChecker.error.isEmpty ? nil : portChecker.error {
                    Text(err).foregroundColor(.red).font(.system(size: 11))
                }
                if portChecker.isChecking {
                    ProgressView().tint(theme.accent)
                }
                List(portChecker.results) { r in
                    HStack {
                        Image(systemName: r.isChecking ? "clock" : r.isOpen ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(r.isChecking ? .secondary : r.isOpen ? .green : .red)
                        Text("Port \(r.port)")
                            .font(.system(size: 13, design: .monospaced))
                        Spacer()
                        Text(r.isChecking ? "Checking…" : r.isOpen ? "Open" : "Closed")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(r.isChecking ? .secondary : r.isOpen ? .green : .red)
                    }
                }
                .listStyle(.plain)
                if !portChecker.isChecking && portChecker.results.isEmpty {
                    VStack(spacing: 8) { Image(systemName: "network").font(.system(size: 32)).foregroundColor(.secondary); Text("Port checker").font(.system(size: 13, weight: .medium)); Text("Enter a host to check common ports").font(.system(size: 11)).foregroundColor(.secondary) }.frame(maxWidth: .infinity, minHeight: 120)
                }
            }
            .padding(10)
            .navigationTitle("Ports")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(theme.scheme)
    }
}