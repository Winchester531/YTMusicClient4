import SwiftUI

// MARK: - Bot Settings Sheet

extension BotTab {
    var settingsSheet: some View {
        NavigationView {
            Form {
                Section("VK Token") {
                    HStack {
                        TextField("Access token", text: $tokenInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                            .autocapitalization(.none)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                            .lineLimit(1)
                        Button(action: { showToken.toggle() }) {
                            Image(systemName: showToken ? "eye.slash" : "eye")
                                .foregroundColor(theme.accent)
                        }
                    }
                }
                Section("Peer ID") {
                    TextField("e.g. -244640028", text: $peerIdInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, design: .monospaced))
                        .keyboardType(.numberPad)
                }
                Section("Actions") {
                    Button(action: { bot.saveConfig(token: tokenInput, peerId: peerIdInput) }) {
                        Text("Save & Connect")
                            .frame(maxWidth: .infinity)
                            .foregroundColor(.white)
                            .padding(.vertical, 4)
                            .background(theme.accent)
                            .cornerRadius(10)
                    }
                    Button(action: { bot.disconnect() }) {
                        Text("Disconnect")
                            .frame(maxWidth: .infinity)
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Bot Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Done") { showSettings = false }
                }
            }
        }
        .preferredColorScheme(theme.scheme)
    }
}
