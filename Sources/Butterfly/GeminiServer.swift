import Foundation

/// Where Gemini API calls go. Empty (the default): Google, exactly as before. Otherwise any https server that speaks the
/// same API: a company gateway or proxy, a regional endpoint, a self-hosted relay. Meetings and dictation both follow it.
/// Settings › API Keys › Gemini server.
enum GeminiServer {
    static let defaultsKey = "geminiServer"
    static let google = "https://generativelanguage.googleapis.com"

    /// The base URL to call, or why the setting can't be used. An unusable setting never falls back to Google, so a
    /// gateway token is never sent anywhere the user didn't choose.
    static func resolve(_ raw: String) -> Result<String, Failure> {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return .success(google) }
        guard let c = URLComponents(string: s), c.scheme?.lowercased() == "https", let host = c.host, !host.isEmpty else {
            return .failure(Failure(message: "Use a full https:// address, like https://gemini.example.com"))
        }
        guard c.user == nil, c.password == nil, c.query == nil, c.fragment == nil else {
            return .failure(Failure(message: "Use the address only, without a user name, ?query or #fragment. The key goes in the API key field."))
        }
        var base = "https://" + s.dropFirst("https://".count)
        while base.hasSuffix("/") { base.removeLast() }
        return .success(base)
    }

    struct Failure: LocalizedError { let message: String; var errorDescription: String? { message } }

    static var setting: String { UserDefaults.standard.string(forKey: defaultsKey) ?? "" }

    /// For HTTPS calls; throws with a message that points to Settings when the address isn't usable.
    static func base() throws -> String {
        switch resolve(setting) {
        case .success(let b): return b
        case .failure(let f): throw Failure(message: "Gemini server in Settings: \(f.message)")
        }
    }

    /// The same server for the live (dictation) socket.
    static func socketBase() throws -> String { "wss://" + (try base()).dropFirst("https://".count) }
}
