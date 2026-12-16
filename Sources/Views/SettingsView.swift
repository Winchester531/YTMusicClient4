import SwiftUI
import UIKit

/// Settings screen — player settings (autoplay, background playback) and app settings
/// (download folder, local folders to scan for tracks, about).
struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    // Document-picker state (presented via UIDocumentPickerViewController wrapper).
    @State private var showDownloadFolderPicker = false
    @State private var showLocalFoldersPicker = false

    var body: some View {
        NavigationView {
            List {
                // MARK: Appearance
                Section(header: Text("Appearance").font(.headline)) {
                    HStack {
                        Label("Accent color", systemImage: "paintbrush.fill")
                        Spacer()
                        ColorPicker("", selection: Binding(
                            get: { settings.accentColor },
                            set: { settings.accentColorHex = hexString(from: $0) }
                        ), supportsOpacity: false)
                        .labelsHidden()
                        .frame(width: 44, height: 44)
                    }
                    HStack {
                        Label("Preset colors", systemImage: "circle.grid.2x2")
                        Spacer()
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(presetColors, id: \.hex) { preset in
                                    Button {
                                        settings.accentColorHex = preset.hex
                                    } label: {
                                        Circle()
                                            .fill(preset.color)
                                            .frame(width: 28, height: 28)
                                            .overlay(
                                                Circle().stroke(Color.primary, lineWidth: settings.accentColorHex == preset.hex ? 2 : 0)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                // MARK: Player settings
                Section(header: Text("Player").font(.headline)) {
                    Toggle(isOn: $settings.autoplayEnabled) {
                        Label("Auto-advance to next track", systemImage: "forward.end.fill")
                    }
                    Toggle(isOn: $settings.backgroundPlaybackEnabled) {
                        Label("Background playback", systemImage: "play.circle.fill")
                    }
                }

                // MARK: Downloads & local files
                Section(header: Text("Downloads & Local Files").font(.headline)) {
                    Button {
                        showDownloadFolderPicker = true
                    } label: {
                        HStack {
                            Label("Download folder", systemImage: "arrow.down.circle")
                            Spacer()
                            Text(downloadFolderLabel)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Button {
                        showLocalFoldersPicker = true
                    } label: {
                        HStack {
                            Label("Local music folders", systemImage: "folder.fill")
                            Spacer()
                            Text(localFoldersLabel)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }
                    if !settings.localFoldersBookmarks.isEmpty {
                        ForEach(Array(resolveLocalFolderURLs().enumerated()), id: \.offset) { _, url in
                            HStack {
                                Image(systemName: "folder")
                                    .foregroundColor(.accentColor)
                                Text(url.lastPathComponent)
                                    .lineLimit(1)
                                Spacer()
                                Button {
                                    settings.removeLocalFolder(url)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundColor(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // MARK: About
                Section(header: Text("About").font(.headline)) {
                    HStack {
                        Label("Version", systemImage: "info.circle")
                        Spacer()
                        Text(appVersion)
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Label("Source", systemImage: "link")
                        Spacer()
                        Text("YAYTM")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarItems(trailing: Button("Done") { dismiss() })
        }
        // Document pickers (presented as sheets via UIDocumentPickerViewController wrapper).
        .sheet(isPresented: $showDownloadFolderPicker) {
            FolderPickerSheet(title: "Choose download folder", allowsMultipleSelection: false) { urls in
                if let url = urls.first { settings.setDownloadFolder(url) }
                showDownloadFolderPicker = false
            }
        }
        .sheet(isPresented: $showLocalFoldersPicker) {
            FolderPickerSheet(title: "Choose local music folders", allowsMultipleSelection: true) { urls in
                for url in urls { settings.addLocalFolder(url) }
                showLocalFoldersPicker = false
            }
        }
    }

    // MARK: - Helpers

    private var presetColors: [(hex: String, color: Color)] {
        [
            ("F73333", Color(red: 0.97, green: 0.20, blue: 0.20)),
            ("FF8A00", Color(red: 1.00, green: 0.54, blue: 0.00)),
            ("FFD60A", Color(red: 1.00, green: 0.84, blue: 0.04)),
            ("34C759", Color(red: 0.20, green: 0.78, blue: 0.35)),
            ("00C7BE", Color(red: 0.00, green: 0.78, blue: 0.75)),
            ("0A84FF", Color(red: 0.04, green: 0.52, blue: 1.00)),
            ("5E5CE6", Color(red: 0.37, green: 0.36, blue: 0.90)),
            ("BF5AF2", Color(red: 0.75, green: 0.35, blue: 0.95)),
            ("FF375F", Color(red: 1.00, green: 0.22, blue: 0.37)),
            ("FFFFFF", Color(red: 1.00, green: 1.00, blue: 1.00))
        ]
    }

    private func hexString(from color: Color) -> String {
        let uiColor = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        let ri = Int(round(r * 255))
        let gi = Int(round(g * 255))
        let bi = Int(round(b * 255))
        return String(format: "%02X%02X%02X", ri, gi, bi)
    }

    private var downloadFolderLabel: String {
        if let url = settings.resolveDownloadFolder() { return url.lastPathComponent }
        return "Default (Documents/Downloads)"
    }

    private var localFoldersLabel: String {
        let count = settings.localFoldersBookmarks.count
        if count == 0 { return "None selected" }
        return "\(count) folder\(count == 1 ? "" : "s")"
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        return v
    }

    private func resolveLocalFolderURLs() -> [URL] {
        settings.resolveLocalFolders()
    }
}

