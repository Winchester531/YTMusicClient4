import SwiftUI

// MARK: - Bot Settings Sheet

extension BotTab {
    @State var tokenInput = ""
    @State var peerIdInput = ""

    var settingsSheet: some View {
        NavigationView {
            Form {
                Section("VK Token") {
                    TextField("vk1.a.xxx…", text: $tokenInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                        .autocapitalization(.none)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                }
                Section("Peer ID") {
                    TextField("-244640028", text: $peerIdInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, design: .monospaced))
                        .keyboardType(.numberPad)
                }
                Section("Actions") {
                    Button(action: {
                        bot.saveConfig(token: tokenInput, peerId: peerIdInput)
                        showSettings = false
                    }) {
                        Text("Save & Connect")
                            .frame(maxWidth: .infinity)
                            .foregroundColor(.white)
                            .padding(.vertical, 4)
                            .background(theme.accent)
                            .cornerRadius(10)
                    }
                    Button(action: {
                        bot.disconnect()
                        showSettings = false
                    }) {
                        Text("Disconnect")
                            .frame(maxWidth: .infinity)
                            .foregroundColor(.red)
                    }
                }
                Section("Info") {
                    Text("Enter your VK community token and peer ID. The bot on PC will respond to messages.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Bot Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Done") { showSettings = false }
                }
            }
            .onAppear {
                tokenInput = bot.token
                peerIdInput = bot.peerId
            }
        }
        .preferredColorScheme(theme.scheme)
    }
}

