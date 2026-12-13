import SwiftUI

/// A reusable image view that loads a remote URL with a placeholder and error fallback.
struct AsyncImageView: View {
    let url: URL?
    var cornerRadius: CGFloat = 8
    var placeholderColor: Color = .gray.opacity(0.2)

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(placeholderColor)

            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            } else if failed {
                Image(systemName: "music.note")
                    .foregroundColor(.gray)
                    .font(.title2)
            } else {
                ProgressView()
                    .scaleEffect(0.7)
            }
        }
        .onAppear { Task { await loadImage() } }
        .onChange(of: url?.absoluteString) { _ in
            image = nil
            failed = false
            Task { await loadImage() }
        }
    }

    private func loadImage() async {
        guard let url = url else { failed = true; return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            image = UIImage(data: data)
            if image == nil { failed = true }
        } catch {
            failed = true
        }
    }
}
