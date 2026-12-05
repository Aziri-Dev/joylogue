import Foundation

/// A resolved link and when it was resolved (the resolver applies the 7-day TTL).
nonisolated struct CachedLinkResolution: Codable, Equatable, Sendable {
    var resolution: LinkResolution
    var resolvedAt: Date
}

/// Storage for resolved links (Expo: the `link_resolutions` SQLite table). Not the game
/// library, so it lives in a small JSON file rather than SwiftData.
nonisolated protocol LinkResolutionCache: Sendable {
    func value(for key: String) async -> CachedLinkResolution?
    func store(_ value: CachedLinkResolution, for key: String) async
    func remove(for key: String) async
    func removeAll() async
}

/// In memory (UI tests, previews, unit tests).
actor InMemoryLinkResolutionCache: LinkResolutionCache {
    private var values: [String: CachedLinkResolution] = [:]

    init(values: [String: CachedLinkResolution] = [:]) {
        self.values = values
    }

    func value(for key: String) -> CachedLinkResolution? { values[key] }
    func store(_ value: CachedLinkResolution, for key: String) { values[key] = value }
    func remove(for key: String) { values[key] = nil }
    func removeAll() { values.removeAll() }
}

/// A JSON file in Caches (the system may purge it; it is only a cache).
actor FileLinkResolutionCache: LinkResolutionCache {
    static var defaultURL: URL {
        URL.cachesDirectory.appending(path: "link-resolutions.json")
    }

    private let fileURL: URL
    private var values: [String: CachedLinkResolution]?

    init(fileURL: URL = FileLinkResolutionCache.defaultURL) {
        self.fileURL = fileURL
    }

    func value(for key: String) -> CachedLinkResolution? { loaded()[key] }

    func store(_ value: CachedLinkResolution, for key: String) {
        var values = loaded()
        values[key] = value
        save(values)
    }

    func remove(for key: String) {
        var values = loaded()
        values[key] = nil
        save(values)
    }

    func removeAll() {
        save([:])
    }

    private func loaded() -> [String: CachedLinkResolution] {
        if let values { return values }
        let decoded = (try? Data(contentsOf: fileURL)).flatMap { try? JSONDecoder().decode([String: CachedLinkResolution].self, from: $0) }
        values = decoded ?? [:]
        return values ?? [:]
    }

    private func save(_ newValues: [String: CachedLinkResolution]) {
        values = newValues
        // A failed write only costs a re-resolve later.
        try? JSONEncoder().encode(newValues).write(to: fileURL, options: .atomic)
    }
}
