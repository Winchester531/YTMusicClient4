import SwiftUI

// MARK: - VK Bot Client (iOS 15)

struct VKMessage: Identifiable {
    let id: Int
    let fromId: Int
    let text: String
    let date: Int
    let isFromBot: Bool
}

class BotClient: ObservableObject {
    @Published var isConfigured = false
    @Published var isOnline = false
    @Published var isLoading = false
    @Published var messages: [VKMessage] = []
    @Published var token = ""
    @Published var peerId = ""
    @Published var errorText = ""

    private let defaults = UserDefaults.standard
    private let tokenKey = "vk_token"
    private let peerIdKey = "vk_peer_id"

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
        messages = []
    }

    func refresh() {
        guard isConfigured else { return }
        isLoading = true
        errorText = ""

        let peerIdInt = Int(peerId) ?? 0
        guard peerIdInt != 0 else {
            errorText = "Invalid peer ID"
            isLoading = false
            return
        }

        var components = URLComponents(string: "https://api.vk.com/method/messages.getHistory")!
        components.queryItems = [
            URLQueryItem(name: "access_token", value: token),
            URLQueryItem(name: "v", value: "5.199"),
            URLQueryItem(name: "peer_id", value: String(peerIdInt)),
            URLQueryItem(name: "count", value: "20")
        ]

        guard let url = components.url else {
            errorText = "Invalid URL"
            isLoading = false
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            DispatchQueue.main.async {
                self?.isLoading = false
                if let error = error {
                    self?.errorText = "Error: \\(error.localizedDescription)"
                    self?.isOnline = false
                    return
                }
                guard let data = data else {
                    self?.errorText = "No data received"
                    self?.isOnline = false
                    return
                }
                do {
                    let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                    if let error = json?["error"] as? [String: Any] {
                        let msg = error["error_msg"] as? String ?? "Unknown error"
                        self?.errorText = "VK error: \\(msg)"
                        self?.isOnline = false
                        return
                    }
                    if let response = json?["response"] as? [String: Any],
                       let items = response["items"] as? [[String: Any]] {
                        self?.isOnline = true
                        self?.errorText = ""
                        var msgs: [VKMessage] = []
                        for item in items {
                            let id = item["id"] as? Int ?? 0
                            let fromId = item["from_id"] as? Int ?? 0
                            let text = item["text"] as? String ?? ""
                            let date = item["date"] as? Int ?? 0
                            let isFromBot = fromId == peerIdInt
                            msgs.append(VKMessage(id: id, fromId: fromId, text: text, date: date, isFromBot: isFromBot))
                        }
                        self?.messages = msgs.reversed()
                    } else {
                        self?.errorText = "No messages found"
                        self?.isOnline = false
                    }
                } catch {
                    self?.errorText = "Parse error: \\(error.localizedDescription)"
                    self?.isOnline = false
                }
            }
        }.resume()
    }

    func sendMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, isConfigured else { return }
        isLoading = true

        let peerIdInt = Int(peerId) ?? 0
        guard peerIdInt != 0 else {
            errorText = "Invalid peer ID"
            isLoading = false
            return
        }

        var components = URLComponents(string: "https://api.vk.com/method/messages.send")!
        components.queryItems = [
            URLQueryItem(name: "access_token", value: token),
            URLQueryItem(name: "v", value: "5.199"),
            URLQueryItem(name: "peer_id", value: String(peerIdInt)),
            URLQueryItem(name: "message", value: trimmed),
            URLQueryItem(name: "random_id", value: String(Int.random(in: 1...2147483647)))
        ]

        guard let url = components.url else {
            errorText = "Invalid URL"
            isLoading = false
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            DispatchQueue.main.async {
                self?.isLoading = false
                if let error = error {
                    self?.errorText = "Error: \\(error.localizedDescription)"
                    return
                }
                guard let data = data else {
                    self?.errorText = "No data received"
                    return
                }
                do {
                    let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                    if let error = json?["error"] as? [String: Any] {
                        let msg = error["error_msg"] as? String ?? "Unknown error"
                        self?.errorText = "VK error: \\(msg)"
                        return
                    }
                    self?.errorText = ""
                    self?.refresh()
                } catch {
                    self?.errorText = "Parse error: \\(error.localizedDescription)"
                }
            }
        }.resume()
    }
}
