import Foundation
import Network
import SwiftUI\nimport Darwin\nimport Darwin\nimport Darwin
import Darwin

struct NetworkDevice: Identifiable, Codable {
    let id = UUID()
    var host: String
    var ip: String
    var ports: [Int]
    var hostname: String?
    var isUp: Bool
}

final class LocalNetworkScanner: NSObject, ObservableObject {
    @Published var devices: [NetworkDevice] = []
    @Published var isScanning = false
    @Published var progress: Double = 0
    @Published var subnet: String = ""

    private var timer: Timer?

    func currentSubnet() -> String? {
        var addresses: [String] = []
        var interfaces = [SCNetworkInterface]()
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&ifaddr) == 0 {
            var ptr = ifaddr
            while let p = ptr {
                let iface = p.pointee
                if let addr = iface.ifa_addr {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    var address = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(addr, socklen_t(MemoryLayout<sockaddr_in>.size), &hostname, socklen_t(hostname.count), &address, socklen_t(address.count), NI_NUMERICHOST) == 0 {
                        let ip = String(cString: address)
                        if ip.contains(".") && !ip.hasPrefix("127.") && !ip.hasPrefix("169.254.") {
                            addresses.append(ip)
                        }
                    }
                }
                ptr = iface.ifa_next
            }
            freeifaddrs(ifaddr)
        }
        guard let ip = addresses.first else { return nil }
        let parts = ip.split(separator: ".")
        guard parts.count == 4 else { return nil }
        return "\(parts[0]).\(parts[1]).\(parts[2]).0/24"
    }

    func scan() {
        guard let subnet = currentSubnet() else { return }
        self.subnet = subnet
        isScanning = true
        devices = []
        progress = 0
        let parts = subnet.split(separator: ".")
        let base = "\(parts[0]).\(parts[1]).\(parts[2])"
        let queue = DispatchQueue(label: "scan", attributes: .concurrent)
        let group = DispatchGroup()
        let lock = NSLock()
        var found: [NetworkDevice] = []
        var completed = 0
        let total = 254
        for i in 1...254 {
            group.enter()
            queue.async {
                let ip = "\(base).\(i)"
                let isUp = self.ping(ip: ip)
                if isUp {
                    let ports = self.scanPorts(ip: ip)
                    let device = NetworkDevice(host: ip, ip: ip, ports: ports, hostname: nil, isUp: true)
                    lock.lock()
                    found.append(device)
                    lock.unlock()
                }
                completed += 1
                DispatchQueue.main.async {
                    self.progress = Double(completed) / Double(total)
                }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            lock.lock()
            self.devices = found.sorted { $0.ip < $1.ip }
            lock.unlock()
            self.isScanning = false
            self.progress = 1.0
        }
    }

    private func ping(ip: String) -> Bool {
        // Use BSD ping via sysctl-like approach: attempt TCP connection to common ports
        for port in [80, 443, 22, 8080, 445, 139] {
            if tcpConnect(ip: ip, port: port, timeout: 0.4) { return true }
        }
        return false
    }

    private func scanPorts(ip: String) -> [Int] {
        let commonPorts = [21,22,23,25,53,80,110,143,443,445,993,995,1433,3306,3389,5432,5900,8080,8443]
        var open: [Int] = []
        for port in commonPorts {
            if tcpConnect(ip: ip, port: port, timeout: 0.3) { open.append(port) }
        }
        return open
    }

    private func tcpConnect(ip: String, port: Int, timeout: Double) -> Bool {
        let host = ip
        let portNum = in_port_t(port)
        let addr = inet_addr(host)
        guard addr != INADDR_NONE else { return false }
        var sin = sockaddr_in()
        sin.sin_family = sa_family_t(AF_INET)
        sin.sin_port = portNum.bigEndian
        sin.sin_addr = in_addr(s_addr: addr)
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var tv = timeval(tv_sec: Int(timeout), tv_usec: Int((timeout - Double(Int(timeout))) * 1_000_000))
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        let res = withUnsafePointer(to: &sin) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                connect(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return res == 0
    }
}
