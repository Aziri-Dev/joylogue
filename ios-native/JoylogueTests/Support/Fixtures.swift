import Foundation

/// Loads the JSON fixtures recorded from the proxy (`JoylogueTests/Fixtures/*.json`).
nonisolated enum Fixtures {
    enum Name: String, CaseIterable, Sendable {
        case search, gameDetail = "game-detail", upcoming, recommendations, playtimes, genre
        case errorBadRequest = "error-bad-request"
    }

    private final class BundleToken {}

    static var bundle: Bundle { Bundle(for: BundleToken.self) }

    static func data(_ name: Name) throws -> Data {
        let url = bundle.url(forResource: name.rawValue, withExtension: "json")
            ?? bundle.url(forResource: name.rawValue, withExtension: "json", subdirectory: "Fixtures")
        guard let url else { throw CocoaError(.fileNoSuchFile) }
        return try Data(contentsOf: url)
    }

    static func decode<T: Decodable>(_ name: Name, as type: T.Type = T.self) throws -> T {
        try JSONDecoder().decode(T.self, from: data(name))
    }
}
