import SwiftUI

/// Search tab — search YouTube Music and play results directly.
struct SearchView: View {
    @EnvironmentObject var player: PlayerManager
    @State private var query = ""
    @State private var results: [SearchResult] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @FocusState private var searchFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search music, artists, albums...", text: $query)
                        .focused($searchFocused)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit { Task { await performSearch() } }
                    if !query.isEmpty {
                        Button { query = ""; results = [] } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(10)
                .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.top, 8)

                Divider()
                    .padding(.top, 12)

                // Results list
                if isLoading {
                    ProgressView()
                        .scaleEffect(1.5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = errorMessage {
                    VStack(spacing: 12) {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Text(error)
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                        Button("Retry") { Task { await performSearch() } }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding(32)
                } else if results.isEmpty && !query.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "music.note.list")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Text("No results for \"\(query)\"")
                            .foregroundColor(.secondary)
                    }
                    .padding(32)
                } else if results.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 60))
                            .foregroundColor(.secondary.opacity(0.5))
                        Text("Search for music, artists and albums")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(results) { result in
                            SearchResultRow(result: result)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Search")
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .onChange(of: query) { newValue in
            // Debounce search after 0.5s of no typing.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 500_000_000)
                if query == newValue && !newValue.isEmpty {
                    await performSearch()
                }
            }
        }
    }

    private func performSearch() async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { results = []; return }
        isLoading = true
        errorMessage = nil
        do {
            results = try await YTMusicAPI.shared.search(query: q, limit: 20)
        } catch let err as YTMusicError {
            errorMessage = err.errorDescription ?? "Search failed"
            results = []
        } catch {
            errorMessage = "Search failed: \(error.localizedDescription)"
            results = []
        }
        isLoading = false
    }
}
