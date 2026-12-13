import Foundation
import JavaScriptCore

/// Generates a PoToken (Proof of Origin Token) by running the JS challenge that YouTube
/// Music embeds in the player response. This is required for stream URLs to be valid;
/// without it YouTube returns "requires sign-in" / HTTP 400 even with a valid cookie.
///
/// The challenge is a self-contained JS function that takes a `challenge` object and
/// returns a token string. We run it in JavaScriptCore (the same JS engine the web player uses).
final class PoTokenManager {
    static let shared = PoTokenManager()

    private init() {}

    /// Generate a PoToken from the player response JSON. Returns nil if no challenge is present.
    func generatePoToken(from playerResponse: [String: Any]) -> String? {
        // The challenge lives in playbackTracking.jsChallenge (a string of JS code).
        guard let playbackTracking = playerResponse["playbackTracking"] as? [String: Any],
              let jsChallenge = playbackTracking["jsChallenge"] as? String,
              !jsChallenge.isEmpty else {
            return nil
        }

        // The JS challenge is a function expression; wrap it so the result is accessible.
        let wrapped = "(function(){ \(jsChallenge) })()"

        let context = JSContext()
        context?.exceptionHandler = { _, _ in }
        guard let token = context?.evaluateScript(wrapped) else { return nil }
        guard let tokenString = token.toString(), !tokenString.isEmpty else { return nil }
        return tokenString
    }

    /// Extract the PoToken from a player response and return it as a string.
    /// Returns nil if the challenge is not present (older clients don't need it).
    func poToken(from playerResponse: [String: Any]) -> String? {
        return generatePoToken(from: playerResponse)
    }
}
