import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// A sheet that presents a folder picker (single or multiple selection) and returns the chosen URL(s).
struct FolderPickerSheet: UIViewControllerRepresentable {
    let title: String
    var allowsMultipleSelection: Bool = false
    /// Called with all picked URLs (empty array if cancelled / nothing selected).
    let onPicked: ([URL]) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        // Use "public.folder" content type to pick a folder from the Files app.
        let folderType = UTType("public.folder") ?? .data
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [folderType], asCopy: false)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = allowsMultipleSelection
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPicked: onPicked) }

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPicked: ([URL]) -> Void
        init(onPicked: @escaping ([URL]) -> Void) { self.onPicked = onPicked }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            // Start security scope for each picked URL so the caller can read them; caller stops when done.
            onPicked(urls)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onPicked([])
        }
    }
}

