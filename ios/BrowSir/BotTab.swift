import SwiftUI

// MARK: - VK Bot Tab (iOS 15)

struct BotTab: View {
    @EnvironmentObject var theme: ThemeManager
    @StateObject var bot = BotClient()
    @State var messageText = ""
    @State var showSettings = false
    @State var tokenInput = ""
    @State var peerIdInput = ""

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
                        Text("Peer: \(bot.peerId)")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .padding(10)
                    .background(theme.background)

                    // Infected PCs section
                    if !bot.infectedPCs.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Infected PCs (\(bot.infectedPCs.count))")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(theme.accent)
                                .padding(.horizontal, 10)
                                .padding(.top, 6)
                            ForEach(bot.infectedPCs) { pc in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(pc.isOnline ? .green : .red)
                                        .frame(width: 8, height: 8)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pc.name)
                                            .font(.system(size: 12, weight: .medium))
                                        Text("\(pc.hostname) | CPU: \(pc.cpus) | RAM: \(pc.ram) GB | Up: \(pc.uptime) min")
                                            .font(.system(size: 9))
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Text(pc.isOnline ? "ONLINE" : "OFFLINE")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(pc.isOnline ? .green : .red)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(theme.background)
                            }
                        }
                        .background(theme.background)
                    }


                    Divider()

                    if !bot.logs.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Logs")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.top, 4)
                            ScrollView {
                                VStack(alignment: .leading, spacing: 2) {
                                    ForEach(bot.logs, id: \.self) { log in
                                        Text(log)
                                            .font(.system(size: 9, design: .monospaced))
                                            .foregroundColor(.secondary)
                                            .padding(.horizontal, 10)
                                    }
                                }
                                .padding(.bottom, 4)
                            }
                            .frame(maxHeight: 120)
                        }
                        .background(theme.background)
                    }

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
        .onAppear {
            bot.loadConfig()
            tokenInput = bot.token
            peerIdInput = bot.peerId
        }
    }
}







