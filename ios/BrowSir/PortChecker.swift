import SwiftUI
import Foundation

struct PortResult: Identifiable {
    let id = UUID()
    let port: Int
    var isOpen: Bool = false
    var isChecking: Bool = false
}

final class PortChecker: ObservableObject {
    @Published var host = ""
    @Published var results: [PortResult] = []
    @Published var isChecking = false
    @Published var error = ""

    let commonPorts = [21, 22, 23, 25, 53, 80, 110, 143, 443, 445, 993, 995, 3306, 3389, 8080, 8443]

    func check(host: String, ports: [Int]? = nil) {
        let h = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !h.isEmpty else { error = "Enter a host"; return }
        self.host = h
        error = ""
        let list = ports ?? commonPorts
        results = list.map { PortResult(port: $0, isChecking: true) }
        isChecking = true
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            for i in list.indices {
                let open = self.probe(host: h, port: list[i])
                DispatchQueue.main.async {
                    if i < self.results.count {
                        self.results[i].isOpen = open
                        self.results[i].isChecking = false
                    }
                }
            }
            DispatchQueue.main.async { self.isChecking = false }
        }
    }

    private func probe(host: String, port: Int) -> Bool {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        hints.ai_flags = AI_NUMERICHOST
        var res: UnsafeMutablePointer<addrinfo>?
        let rc = getaddrinfo(host, String(port), &hints, &res)
        guard rc == 0, let res = res else { return false }
        defer { freeaddrinfo(res) }
        let fd = socket(res.pointee.ai_family, res.pointee.ai_socktype, res.pointee.ai_protocol)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var tv = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        let connectRC = connect(fd, res.pointee.ai_addr, res.pointee.ai_addrlen)
        return connectRC == 0
    }
}