import SwiftUI

extension ContentView {
    var downloadsTab: some View {
        NavigationView {
            List {
                ForEach(downloads.items) { item in
                    HStack(spacing: 10) {
                        Image(systemName: item.state == .completed ? "checkmark.circle.fill" : item.state == .failed ? "xmark.circle.fill" : "arrow.down.circle")
                            .foregroundColor(item.state == .completed ? .green : item.state == .failed ? .red : theme.accent)
                            .font(.system(size: 20))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.filename)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                            Text("\(ByteCountFormatter.string(fromByteCount: item.bytes, countStyle: .file)) · \(item.state.rawValue)")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                            if item.state == .downloading {
                                ProgressView(value: item.progress)
                                    .tint(theme.accent)
                                    .scaleEffect(0.6)
                            }
                        }
                        Spacer()
                        Button(action: { downloads.delete(item.id) }) {
                            Image(systemName: "trash")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                if downloads.items.isEmpty {
                    VStack(spacing: 8) { Image(systemName: "arrow.down.circle").font(.system(size: 32)).foregroundColor(.secondary); Text("No downloads").font(.system(size: 13, weight: .medium)); Text("Download files from the web").font(.system(size: 11)).foregroundColor(.secondary) }.frame(maxWidth: .infinity, minHeight: 120)
                }
            }
            .navigationTitle("Downloads")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { downloads.add(urlString: url) }) {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .preferredColorScheme(theme.scheme)
    }

    var networkTab: some View {
        NavigationView {
            List {
                HStack {
                    Text("Subnet: \(scanner.subnet.isEmpty ? "—" : scanner.subnet)")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(action: { scanner.scan() }) {
                        Text(scanner.isScanning ? "Scanning…" : "Scan")
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(theme.accent)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    .disabled(scanner.isScanning)
                }
                if scanner.isScanning {
                    ProgressView(value: scanner.progress)
                        .tint(theme.accent)
                }
                ForEach(scanner.devices) { device in
                    HStack(spacing: 10) {
                        Image(systemName: "wifi")
                            .foregroundColor(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(device.ip)
                                .font(.system(size: 13, weight: .medium))
                            Text("Ports: \(device.ports.map(String.init).joined(separator: ", "))")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                if !scanner.isScanning && scanner.devices.isEmpty {
                    VStack(spacing: 8) { Image(systemName: "network").font(.system(size: 32)).foregroundColor(.secondary); Text("No devices").font(.system(size: 13, weight: .medium)); Text("Tap Scan to find devices on your network").font(.system(size: 11)).foregroundColor(.secondary) }.frame(maxWidth: .infinity, minHeight: 120)
                }
            }
            .navigationTitle("Network")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(theme.scheme)
    }
}
