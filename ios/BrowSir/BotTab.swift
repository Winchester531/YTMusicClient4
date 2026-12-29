import SwiftUI

// MARK: - VK Bot Tab (iOS 15)

struct BotTab: View {
    @EnvironmentObject var theme: ThemeManager
    @StateObject var bot = BotClient()
    @State var messageText = ""
    @State var showSettings = false`n    @State var tokenInput = ""`n    @State var peerIdInput = ""

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack {
                    Text("Bot")
                        .font(.system(size: 16, weight: .semibold))
                    Spacer()
                    Button(action: { showSettings = true }) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 14))
                            .foregroundColor(theme.accent)
                    }
                    Button(action: { bot.refresh() }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14))
                            .foregroundColor(theme.accent)
                    }
                    .disabled(bot.isLoading)
                }
                .padding(10)
                .background(theme.background)

                Divider()

                if !bot.isConfigured {
                    VStack(spacing: 12) {
                        Image(systemName: "key")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        Text("Configure VK Bot")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Enter your VK token and peer ID")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Button(action: { showSettings = true }) {
                            Text("Configure")
                                .font(.system(size: 14, weight: .semibold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(theme.accent)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    HStack {
                        Circle()
                            .fill(bot.isOnline ? .green : .red)
                            .frame(width: 10, height: 10)
                        Text(bot.isOnline ? "Online" : "Offline")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Text("Peer: \\(bot.peerId)")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .padding(10)
                    .background(theme.background)

                    Divider()

                    if !bot.errorText.isEmpty {
                        Text(bot.errorText)
                            .font(.system(size: 11))
                            .foregroundColor(.red)
                            .padding(8)
                            .background(theme.background)
                    }

                    List {
                        ForEach(bot.messages) { msg in
                            HStack(alignment: .top, spacing: 8) {
                                if msg.isFromBot {
                                    Image(systemName: "cpu")
                                        .foregroundColor(theme.accent)
                                        .font(.system(size: 12))
                                } else {
                                    Image(systemName: "iphone")
                                        .foregroundColor(.green)
                                        .font(.system(size: 12))
                                }
                                Text(msg.text)
                                    .font(.system(size: 13))
                                    .lineLimit(6)
                                Spacer()
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .listStyle(.plain)

                    HStack(spacing: 8) {
                        TextField("Type a message…", text: $messageText)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 13))
                            .onSubmit { bot.sendMessage(messageText); messageText = "" }
                        Button(action: { bot.sendMessage(messageText); messageText = "" }) {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .frame(width: 36, height: 36)
                                .background(theme.accent)
                                .foregroundColor(.white)
                                .clipShape(Circle())
                        }
                        .disabled(messageText.trimmingCharacters(in: .whitespaces).isEmpty || bot.isLoading)
                    }
                    .padding(10)
                    .background(theme.background)
                    .overlay(Divider(), alignment: .top)
                }
            }
            .navigationTitle("Bot")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(theme.scheme)
        .sheet(isPresented: $showSettings) { settingsSheet }
        .onAppear {\n            bot.loadConfig()\n            tokenInput = bot.token\n            peerIdInput = bot.peerId\n        }
    }
}


