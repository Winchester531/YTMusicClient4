import SwiftUI

/// Account sheet — shows sign-in status and lets the user sign out.
/// (Signing in is mandatory and happens via the full-screen Google gate before this view is reachable.)
struct AccountView: View {
    @EnvironmentObject var auth: AuthManager
    @Environment(\.dismiss) private var dismiss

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
                            dismiss()
                        } label: {
                            Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)

                        Button {
                            // Sign out (clears the session + cookies) — this re-triggers the mandatory Google sign-in gate.
                            auth.signOut()
                            dismiss()
                        } label: {
                            Label("Sign in again with Google", systemImage: "arrow.clockwise.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    } else {
                        Text("You are not signed in. Sign out and sign back in via the Google window to continue.")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(16)
            }
            .navigationTitle("Account")
            .navigationBarItems(trailing: Button("Done") { dismiss() })
        }
    }
}
