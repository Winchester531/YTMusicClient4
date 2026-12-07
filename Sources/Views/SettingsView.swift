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
                        Text("YouTube Music client")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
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

