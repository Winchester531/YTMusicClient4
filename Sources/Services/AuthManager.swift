import Foundation
import Security
import WebKit

/// Manages YouTube Music authentication state.
///
/// Sign-in happens either by signing in with Google on music.youtube.com inside the app's
/// web window (cookies are picked up automatically) or by pasting a `__Secure-3PAPISID` cookie.
/// The session is stored in the Keychain and reused for every API request so that tracks can be played.
final class AuthManager: ObservableObject {
    static let shared = AuthManager()

    /// The origin used by YouTube Music (must match what ytmusicapi uses).
    private let origin = "https://music.youtube.com"

    @Published private(set) var isLoggedIn = false
    @Published private(set) var cookieString: String?

    private init() {
        loadFromKeychain()
    }

    // MARK: - Sign in / sign out

    /// Validate and store a cookie. Accepts either the raw `__Secure-3PAPISID` value or a full cookie header string.
    func signIn(cookieHeader: String) throws {
        let trimmed = cookieHeader.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AuthError.emptyCookie }

        // Extract the sapisid value (works for both raw and full header forms).
        let sapisid = extractSapisid(from: trimmed) ?? trimmed
        guard !sapisid.isEmpty else { throw AuthError.invalidCookie }

        // Store the original string (full cookie header or raw value) so we can send it back as Cookie.
        let stored = trimmed.contains("=") ? trimmed : "__Secure-3PAPISID=\(trimmed)"
        try saveToKeychain(stored)
        cookieString = stored
        isLoggedIn = true
    }

    func signOut() {
        deleteFromKeychain()
        cookieString = nil
        isLoggedIn = false
        // Clear the in-app web view session too (cookies/cache) so a fresh Google window starts clean.
        WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: Date(timeIntervalSince1970: 0)) { }
    }

    // MARK: - Headers

    /// The Cookie header value to send with requests.
    var cookieHeaderValue: String? { cookieString }

    /// Compute a fresh SAPISIDHASH authorization header (timestamp changes every call).
    func authorizationHeader() -> String? {
        guard let sapisid = extractSapisid(from: cookieString ?? "") else { return nil }
        let ts = Int(Date().timeIntervalSince1970)
        // ytmusicapi: sha1(unix_timestamp + " " + sapisid + " " + origin)
        let input = "\(ts) \(sapisid) \(origin)"
        let hash = SHA1.hash(input)
        return "SAPISIDHASH \(ts)_\(hash)"
    }

    // MARK: - Cookie parsing

    private func extractSapisid(from cookieString: String) -> String? {
        let trimmed = cookieString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.contains("=") && !trimmed.contains(";") {
            // Raw sapisid value (no key prefix).
            return trimmed.isEmpty ? nil : trimmed
        }
        for part in trimmed.split(separator: ";") {
            let kv = part.trimmingCharacters(in: .whitespacesAndNewlines)
            // Try the most specific prefix first (__Secure-3PAPISID before SAPISID).
            for prefix in ["__Secure-3PAPISID=", "__Host-3PAPISID=", "SAPISID="] {
                if kv.hasPrefix(prefix) {
                    var value = String(kv.dropFirst(prefix.count))
                    // Strip surrounding quotes (ytmusicapi does .replace('\"', \"\")).
                    value = value.replacingOccurrences(of: "\"", with: "")
                    return value.isEmpty ? nil : value
                }
            }
        }
        // Fallback: if the string looks like a raw sapisid (no key=value structure), use it as-is.
        if !trimmed.contains(" ") && trimmed.count > 10 { return trimmed }
        return nil
    }

    // MARK: - Keychain storage

    private let service = "com.ytmusicclient.auth"
    private let account = "cookie"

    private func saveToKeychain(_ cookie: String) throws {
        deleteFromKeychain() // remove any stale entry first
        guard let data = cookie.data(using: .utf8) else { throw AuthError.invalidCookie }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            // Accessible after first unlock (not just while the device is unlocked).
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw AuthError.keychainSaveFailed(status) }
    }

    private func loadFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return }
        if let s = String(data: data, encoding: .utf8), !s.isEmpty {
            cookieString = s
            isLoggedIn = true
        }
    }

    private func deleteFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Errors

enum AuthError: LocalizedError {
    case emptyCookie
    case invalidCookie
    case keychainSaveFailed(OSStatus)

    var errorDescription: String? {
        switch self {
        case .emptyCookie: return "Please paste your cookie."
        case .invalidCookie: return "That doesn't look like a valid YouTube Music cookie. Make sure it contains __Secure-3PAPISID."
        case .keychainSaveFailed(let status): return "Could not save the cookie to Keychain (status \(status))."
        }
    }
}

// MARK: - Pure Swift SHA1 (for SAPISIDHASH)

/// Minimal, dependency-free SHA1 implementation used for YouTube Music authorization header.
enum SHA1 {
    static func hash(_ input: String) -> String {
        let bytes = Array(input.utf8)
        var h0: UInt32 = 0x67452301
        var h1: UInt32 = 0xEFCDAB89
        var h2: UInt32 = 0x98BADCFE
        var h3: UInt32 = 0x10325476
        var h4: UInt32 = 0xC3D2E1F0

        // Pre-processing: pad message.
        let bitLen = UInt64(bytes.count) * 8
        var msg = bytes
        msg.append(0x80)
        while msg.count % 64 != 56 { msg.append(0x00) }
        for i in (0..<8).reversed() {
            msg.append(UInt8((bitLen >> UInt64(i * 8)) & 0xff))
        }

        // Process each 512-bit block.
        for chunkStart in stride(from: 0, to: msg.count, by: 64) {
            var w = [UInt32](repeating: 0, count: 80)
            for i in 0..<16 {
                let j = chunkStart + i * 4
                w[i] = (UInt32(msg[j]) << 24) | (UInt32(msg[j+1]) << 16) | (UInt32(msg[j+2]) << 8) | UInt32(msg[j+3])
            }
            for i in 16..<80 {
                w[i] = rotateLeft(w[i-3] ^ w[i-8] ^ w[i-14] ^ w[i-16], by: 1)
            }

            var a = h0, b = h1, c = h2, d = h3, e = h4
            for i in 0..<80 {
                let f: UInt32
                let k: UInt32
                switch i {
                case 0..<20:
                    f = (b & c) | ((~b) & d); k = 0x5A827999
                case 20..<40:
                    f = b ^ c ^ d; k = 0x6ED9EBA1
                case 40..<60:
                    f = (b & c) | (b & d) | (c & d); k = 0x8F1BBCDC
                default:
                    f = b ^ c ^ d; k = 0xCA62C1D6
                }
                let temp = rotateLeft(a, by: 5) &+ f &+ e &+ k &+ w[i]
                e = d; d = c; c = rotateLeft(b, by: 30); b = a; a = temp
            }
            h0 = h0 &+ a; h1 = h1 &+ b; h2 = h2 &+ c; h3 = h3 &+ d; h4 = h4 &+ e
        }

        let words = [h0, h1, h2, h3, h4]
        var digest: [UInt8] = []
        for word in words {
            digest.append(UInt8((word >> 24) & 0xff))
            digest.append(UInt8((word >> 16) & 0xff))
            digest.append(UInt8((word >> 8) & 0xff))
            digest.append(UInt8(word & 0xff))
        }
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func rotateLeft(_ x: UInt32, by n: UInt32) -> UInt32 {
        (x << n) | (x >> (32 - n))
    }
}
