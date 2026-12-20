import Foundation
import SwiftUI\nimport Darwin\nimport Darwin\nimport Darwin
import Darwin

final class SubdomainSearcher: ObservableObject {
    @Published var results: [String] = []
    @Published var isSearching = false
    @Published var error: String?

    private let commonSubdomains = [
        "www", "mail", "ftp", "smtp", "pop", "imap", "webmail", "admin", "api",
        "dev", "staging", "test", "beta", "app", "portal", "vpn", "remote",
        "blog", "shop", "store", "cdn", "static", "assets", "media", "images",
        "files", "download", "docs", "help", "support", "status", "monitor",
        "ns1", "ns2", "dns", "mx", "autodiscover", "owa", "remote", "mail2",
        "smtp2", "web", "www2", "m", "mobile", "wap", "secure", "ssl", "api2"
    ]

    func search(domain: String) {
        let clean = domain.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
            .split(separator: "/").first.map(String.init) ?? ""
        guard !clean.isEmpty else { error = "Enter a domain"; return }
        isSearching = true
        results = []
        error = nil
        let queue = DispatchQueue(label: "subdomain", attributes: .concurrent)
        let group = DispatchGroup()
        let lock = NSLock()
        var found: [String] = []
        for sub in commonSubdomains {
            group.enter()
            queue.async {
                let host = "\(sub).\(clean)"
                let resolved = self.resolve(host: host)
                if resolved {
                    lock.lock()
                    found.append(host)
                    lock.unlock()
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            lock.lock()
            self.results = found.sorted()
            lock.unlock()
            self.isSearching = false
        }
    }

    private func resolve(host: String) -> Bool {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        var res: UnsafeMutablePointer<addrinfo>?
        let rc = getaddrinfo(host, nil, &hints, &res)
        if rc == 0 && res != nil {
            freeaddrinfo(res)
            return true
        }
        return false
    }
}
