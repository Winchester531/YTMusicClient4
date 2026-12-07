import SwiftUI

/// Account sheet — lets the user sign in with their Google account via YouTube Music (web) or a cookie.
struct AccountView: View {
    @EnvironmentObject var auth: AuthManager
    @Environment(\.dismiss) private var dismiss

    @State private var cookieInput = ""
    @State private var errorMessage: String?
    @State private var isSigningIn = false
    @State private var showWebAuth = false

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
                        // Primary: sign in with Google via the YouTube Music website (in-app window).
                        Button {
                            showWebAuth = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "globe")
                                Text("Sign in with Google")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)

                        Text("Opens music.youtube.com in a window — sign in with your Google account there and the app will pick up your session automatically.")
                            .font(.footnote)
                            .foregroundColor(.secondary)

                        Divider()

                        // Fallback: paste cookie manually.
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Or paste your YouTube Music cookie")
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
                                    if isSigningIn { ProgressView().tint(.white) } else { Text("Sign in with cookie") }
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(isSigningIn || cookieInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }


                    // How to sign in with Google
                    VStack(alignment: .leading, spacing: 8) {
                        Text("How to sign in with Google")
                            .font(.headline)
                        Text("1. Tap “Sign in with Google” above\n2. Sign in with your Google account on music.youtube.com\n3. The app detects the session automatically and signs you in")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .lineSpacing(2)
                        Text("Cookie fallback: open music.youtube.com in a browser, press F12 (or Cmd+Option+I on Mac) → Application/Storage tab → Cookies for music.youtube.com → copy __Secure-3PAPISID and paste it above.")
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
            .navigationBarItems(trailing: Button("Done") { dismiss() })
        }
        .fullScreenCover(isPresented: $showWebAuth) {
            YouTubeMusicAuthView()
                .environmentObject(auth)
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
