import Foundation

/// Build-time configuration from `Config/{Dev,Prod}.xcconfig`, passed through Info.plist keys and
/// read once. Contains only public values; secrets never reach the app.
nonisolated struct AppConfiguration: Sendable, Equatable {
    enum ConfigurationError: Error, Equatable {
        case missing(String)
        case invalid(String)
    }

    /// Base URL of the IGDB proxy function (`…/functions/v1/igdb` or `…/igdb-dev`).
    let igdbProxyURL: URL
    /// Public Supabase anon/publishable key. Public by design.
    let supabaseAnonKey: String
    /// The app's own URL scheme (`joylogue-swift` or `joylogue-swift-dev`).
    let urlScheme: String

    init(igdbProxyURL: URL, supabaseAnonKey: String, urlScheme: String) {
        self.igdbProxyURL = igdbProxyURL
        self.supabaseAnonKey = supabaseAnonKey
        self.urlScheme = urlScheme
    }

    init(infoDictionary: [String: Any]) throws(ConfigurationError) {
        func value(_ key: String) throws(ConfigurationError) -> String {
            guard let raw = infoDictionary[key] as? String else { throw .missing(key) }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("$(") else { throw .missing(key) }
            return trimmed
        }
        let urlString = try value(Keys.igdbProxyURL)
        guard let url = URL(string: urlString), url.scheme == "https", url.host() != nil else {
            throw .invalid(Keys.igdbProxyURL)
        }
        self.init(
            igdbProxyURL: url,
            supabaseAnonKey: try value(Keys.supabaseAnonKey),
            urlScheme: try value(Keys.urlScheme)
        )
    }

    /// Legacy anon keys are JWTs and are also sent as `Authorization: Bearer`.
    var anonKeyIsLegacyJWT: Bool { supabaseAnonKey.hasPrefix("eyJ") }

    /// Read once from the main bundle. A misconfigured build is a programmer error.
    static let current: AppConfiguration = {
        do {
            return try AppConfiguration(infoDictionary: Bundle.main.infoDictionary ?? [:])
        } catch {
            fatalError("Invalid Info.plist configuration: \(error). Check Config/*.xcconfig.")
        }
    }()

    enum Keys {
        static let igdbProxyURL = "JLIGDBProxyURL"
        static let supabaseAnonKey = "JLSupabaseAnonKey"
        static let urlScheme = "JLURLScheme"
    }
}
