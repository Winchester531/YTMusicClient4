import SwiftUI

// MARK: - Local Agent Client (iOS 15)

class BotClient: ObservableObject {
    @Published var isConfigured = false
    @Published var isOnline = false
    @Published var isLoading = false
    @Published var logs: [String] = []
    @Published var commands: [String] = ["/status", "/screenshot", "/logs"]
    @Published var host = ""
    @Published var port = "8765"
    @Published var systemInfo: [String: Any] = [:]

    private let defaults = UserDefaults.standard
    private let hostKey = "agent_host"
    private let portKey = "agent_port"

    func loadConfig() {
        host = defaults.string(forKey: hostKey) ?? ""
        port = defaults.string(forKey: portKey) ?? "8765"
        isConfigured = !host.isEmpty
        if isConfigured { refresh() }
    }

    func saveConfig(host: String, port: String) {
        defaults.set(host, forKey: hostKey)
        defaults.set(port, forKey: portKey)
        self.host = host
        self.port = port
        isConfigured = !host.isEmpty
        if isConfigured { refresh() }
    }

    func disconnect() {
        defaults.removeObject(forKey: hostKey)
        defaults.removeObject(forKey: portKey)
        host = ""
        port = "8765"
        isConfigured = false
        isOnline = false
        logs = []
        systemInfo = [:]
    }

    func baseURL() -> String {
        return "http://\(host):\(port)"
    }

    func refresh() {
        guard isConfigured else { return }
        isLoading = true
        isOnline = false
        logs = ["Checking agent status…"]

        guard let url = URL(string: "\(baseURL())/status") else {
            logs = ["Invalid URL"]
            isLoading = false
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            DispatchQueue.main.async {
                self?.isLoading = false
                if let error = error {
                    self?.logs = ["Error: \(error.localizedDescription)"]
                    self?.isOnline = false
                    return
                }
                guard let data = data else {
                    self?.logs = ["No data received"]
                    self?.isOnline = false
                    return
                }
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if json["ok"] as? Bool == true {
                        self?.isOnline = true
                        self?.systemInfo = json
                        let hostname = json["hostname"] as? String ?? "?"
                        let cpus = json["cpus"] as? Int ?? 0
                        let mem = json["totalMem"] as? Int ?? 0
                        let memGB = mem / 1024 / 1024 / 1024
                        self?.logs = ["✅ Agent online", "Host: \(hostname)", "CPUs: \(cpus)", "RAM: \(memGB) GB"]
                    } else {
                        self?.logs = ["Agent returned error"]
                        self?.isOnline = false
                    }
                } else {
                    self?.logs = ["Invalid response"]
                    self?.isOnline = false
                }
            }
        }.resume()
    }

    func sendCommand(_ command: String) {
        let trimmed = command.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, isConfigured else { return }
        isLoading = true

        if trimmed == "/screenshot" {
            guard let url = URL(string: "\(baseURL())/screenshot") else {
                isLoading = false
                return
            }
            URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
                DispatchQueue.main.async {
                    self?.isLoading = false
                    if let error = error {
                        self?.logs.append("Error: \(error.localizedDescription)")
                        return
                    }
                    if let data = data, data.count > 0 {
                        self?.logs.append("✅ Screenshot received (\(data.count) bytes)")
                    } else {
                        self?.logs.append("No screenshot data")
                    }
                }
            }.resume()
            return
        }

        if trimmed == "/logs" {
            guard let url = URL(string: "\(baseURL())/logs") else {
                isLoading = false
                return
            }
            URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
                DispatchQueue.main.async {
                    self?.isLoading = false
                    if let error = error {
                        self?.logs.append("Error: \(error.localizedDescription)")
                        return
                    }
                    guard let data = data else { return }
                    if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let logs = json["logs"] as? [String] {
                        self?.logs = logs
                    }
                }
            }.resume()
            return
        }

        // /status or custom command
        let cmd = trimmed.hasPrefix("/") ? trimmed : "/\(trimmed)"
        if cmd == "/status" {
            refresh()
            return
        }

        // Custom command via /exec
        let body = "{\"command\":\"\(trimmed.replacingOccurrences(of: "\"", with: "\\\""))\"}"
        guard let url = URL(string: "\(baseURL())/exec") else {
            isLoading = false
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body.data(using: .utf8)

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                self?.isLoading = false
                if let error = error {
                    self?.logs.append("Error: \(error.localizedDescription)")
                    return
                }
                guard let data = data else { return }
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    let stdout = json["stdout"] as? String ?? ""
                    let stderr = json["stderr"] as? String ?? ""
                    let error = json["error"] as? String
                    if let error = error {
                        self?.logs.append("Error: \(error)")
                    } else {
                        self?.logs.append("✅ \(stdout)")
                        if !stderr.isEmpty { self?.logs.append("stderr: \(stderr)") }
                    }
                }
            }
        }.resume()
    }
}
