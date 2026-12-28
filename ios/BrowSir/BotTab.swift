import SwiftUI

// MARK: - VK Bot Client (iOS 15)

struct BotTab: View {
    @EnvironmentObject var theme: ThemeManager
    @StateObject private var bot = BotClient()
    @State private var commandText = ""
    @State private var showToken = false
    @State private var tokenInput = ""
    @State private var peerIdInput = ""
    @State private var showSettings = false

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
                        Text("Enter your VK community token and peer ID to connect.")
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
                        Text("Peer: \(bot.peerId)")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .padding(10)
                    .background(theme.background)

                    Divider()

                    List {
                        Section("Recent Events") {
                            if bot.logs.isEmpty {
                                Text("No events yet")
                                    .foregroundColor(.secondary)
                                    .font(.system(size: 12))
                            }
                            ForEach(bot.logs, id: \.self) { line in
                                Text(line)
                                    .font(.system(size: 10, design: .monospaced))
                                    .lineLimit(3)
                                    .foregroundColor(.secondary)
                            }
                        }
                        Section("Commands") {
                            ForEach(bot.commands, id: \.self) { cmd in
                                Button(action: { bot.sendCommand(cmd) }) {
                                    HStack {
                                        Image(systemName: "terminal")
                                            .foregroundColor(theme.accent)
                                        Text(cmd)
                                            .font(.system(size: 12, design: .monospaced))
                                        Spacer()
                                    }
                                }
                            }
                        }
                    }
                    .listStyle(.plain)

                    HStack(spacing: 8) {
                        TextField("Type a command (e.g. /status)", text: $commandText)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 13))
                            .onSubmit { bot.sendCommand(commandText); commandText = "" }
                        Button(action: { bot.sendCommand(commandText); commandText = "" }) {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .frame(width: 36, height: 36)
                                .background(theme.accent)
                                .foregroundColor(.white)
                                .clipShape(Circle())
                        }
                        .disabled(commandText.trimmingCharacters(in: .whitespaces).isEmpty || bot.isLoading)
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
        .onAppear {
            bot.loadConfig()
            tokenInput = bot.token
            peerIdInput = bot.peerId
        }
    }
}

