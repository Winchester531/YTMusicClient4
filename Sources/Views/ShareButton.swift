import SwiftUI
import UIKit

/// A share button compatible with iOS 15 (uses UIActivityViewController).
/// Replaces ShareLink/SharePreview which are only available on iOS 16+.
struct ShareButton: View {
    let url: URL
    var iconColor: Color = .secondary
    var fontSize: CGFloat? = nil

    @State private var showActivityVC = false

    var body: some View {
        Button {
            showActivityVC = true
        } label: {
            Image(systemName: "square.and.arrow.up")
                .foregroundColor(iconColor)
                .font(fontSize.map { .system(size: $0) } ?? .body)
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showActivityVC) {
            ActivityViewControllerRepresentable(url: url)
        }
    }
}

/// Wraps UIActivityViewController so it can be presented as a sheet.
struct ActivityViewControllerRepresentable: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        return UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
