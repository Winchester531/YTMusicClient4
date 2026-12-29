import SwiftUI

// MARK: - Bot Client (VK API)

class BotClient: ObservableObject {
    @Published var isConfigured = false
    @Published var isOnline = false
    @Published var isLoading = false
    @Published var logs: [String] = []
    @Published var commands: [String] = ["/status", "/logs", "/list", "/help"]
    @Published var token = ""
    @Published var peerId = ""

    private let defaults = UserDefaults.standard
    private let tokenKey = "vk_bot_token"
    private let peerIdKey = "vk_bot_peer_id"

    func loadConfig() {
        token = defaults.string(forKey: tokenKey) ?? ""
        peerId = defaults.string(forKey: peerIdKey) ?? ""
        isConfigured = !token.isEmpty && !peerId.isEmpty
        if isConfigured { refresh() }
    }

    func saveConfig(token: String, peerId: String) {
        defaults.set(token, forKey: tokenKey)
        defaults.set(peerId, forKey: peerIdKey)
        self.token = token
        self.peerId = peerId
        isConfigured = !token.isEmpty && !peerId.isEmpty
        if isConfigured { refresh() }
    }

    func disconnect() {
        defaults.removeObject(forKey: tokenKey)
        defaults.removeObject(forKey: peerIdKey)
        token = ""
        peerId = ""
        isConfigured = false
        isOnline = false
        logs = []
    }

    func refresh() {
        guard isConfigured else { return }
        isLoading = true
        isOnline = false
        logs = ["Checking bot status…"]

        guard let url = URL(string: "https://api.vk.com/method/wall.get?access_token=\(token)&v=5.199&owner_id=\(peerId)&count=5") else {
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
                    if let error = json["error"] as? [String: Any] {
                        let msg = error["error_msg"] as? String ?? "Unknown error"
                        self?.logs = ["VK error: \(msg)"]
                        self?.isOnline = false
                        return
                    }
                    self?.isOnline = true
                    let shortToken = String((self?.token ?? "").prefix(8)); self?.logs = ["Bot is online", "Peer ID: \(self?.peerId ?? "")", "Token: \(shortToken)..."]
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

        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        let randomId = Int.random(in: 1...2147483647)
        guard let url = URL(string: "https://api.vk.com/method/messages.send?access_token=\(token)&v=5.199&peer_id=\(peerId)&message=\(encoded)&random_id=\(randomId)") else {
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
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let error = json["error"] as? [String: Any] {
                        let msg = error["error_msg"] as? String ?? "Unknown error"
                        self?.logs.append("VK error: \(msg)")
                    } else {
                        self?.logs.append("✅ Sent: \(trimmed)")
                    }
                }
            }
        }.resume()
    }
}

