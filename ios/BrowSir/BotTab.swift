import SwiftUI

// MARK: - Local Agent Client (iOS 15)

struct BotTab: View {
    @EnvironmentObject var theme: ThemeManager
    @StateObject var bot = BotClient()
    @State var commandText = ""
    @State var hostInput = ""
    @State var portInput = "8765"
    @State var showSettings = false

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
                        Text("Configure Agent")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Enter the IP address of the PC running Agent.exe")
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
                        Text("\(bot.host):\(bot.port)")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .padding(10)
                    .background(theme.background)

                    Divider()

                    List {
                        Section("Status") {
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
                        TextField("Type a command", text: $commandText)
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
            hostInput = bot.host
            portInput = bot.port
        }
    }
}
