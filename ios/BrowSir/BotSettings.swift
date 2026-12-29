import SwiftUI

// MARK: - Bot Settings Sheet

extension BotTab {
    var settingsSheet: some View {
        NavigationView {
            Form {
                Section("Agent Host") {
                    TextField("e.g. 192.168.1.100", text: $hostInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, design: .monospaced))
                        .autocapitalization(.none)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                }
                Section("Agent Port") {
                    TextField("8765", text: $portInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, design: .monospaced))
                        .keyboardType(.numberPad)
                }
                Section("Actions") {
                    Button(action: { bot.saveConfig(host: hostInput, port: portInput) }) {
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
                Section("Info") {
                    Text("Run Agent.exe on the target PC. Enter its local IP here.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Agent Settings")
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
