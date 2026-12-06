import SwiftUI

/// Account sheet — lets the user sign in with their YouTube Music cookie.
struct AccountView: View {
    @EnvironmentObject var auth: AuthManager
    @Environment(\.dismiss) private var dismiss

    @State private var cookieInput = ""
    @State private var errorMessage: String?
    @State private var isSigningIn = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Status card
                    HStack(spacing: 12) {
                        Image(systemName: auth.isLoggedIn ? "checkmark.circle.fill" : "person.crop.circle")
                            .font(.largeTitle)
                            .foregroundColor(auth.isLoggedIn ? .green : .secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(auth.isLoggedIn ? "Signed in" : "Not signed in")
                                .font(.title3)
                                .bold()
                            Text(auth.isLoggedIn ? "Tracks play and your library is available." : "Sign in to play tracks and see your library.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))

                    if auth.isLoggedIn {
                        Button(role: .destructive) {
                            auth.signOut()
                        } label: {
                            Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                    } else {
                        // Cookie input
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Paste your YouTube Music cookie")
                                .font(.headline)
                            Text("Copy the __Secure-3PAPISID value (or full cookie header) from music.youtube.com in your browser, then paste it here. It is stored securely in the Keychain and never leaves this device except to YouTube Music.")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                            TextEditor(text: $cookieInput)
                                .frame(minHeight: 100)
                                .padding(8)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color(.systemGray6)))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(.separator), lineWidth: 1))
                                .font(.system(.footnote, design: .monospaced))

                            if let error = errorMessage {
                                Text(error)
                                    .font(.footnote)
                                    .foregroundColor(.red)
                            }

                            Button {
                                signIn()
                            } label: {
                                HStack {
                                    if isSigningIn { ProgressView().tint(.white) } else { Text("Sign in") }
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(isSigningIn || cookieInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }

                    // How to get the cookie
                    VStack(alignment: .leading, spacing: 8) {
                        Text("How to get your cookie")
                            .font(.headline)
                        Text("1. Open music.youtube.com in a browser and sign in\n2. Press F12 (or Cmd+Option+I on Mac) → Application/Storage tab\n3. Find __Secure-3PAPISID under Cookies for music.youtube.com\n4. Copy its value and paste it above")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .lineSpacing(2)
                    }
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
                }
                .padding(16)
            }
            .navigationTitle("Account")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func signIn() {
        errorMessage = nil
        isSigningIn = true
        Task { @MainActor in
            do {
                try auth.signIn(cookieHeader: cookieInput)
                // Brief delay so the user sees the success state before dismissing.
                try? await Task.sleep(nanoseconds: 600_000_000)
                dismiss()
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "Sign-in failed. Check your cookie and try again."
            }
            isSigningIn = false
        }
    }
}
