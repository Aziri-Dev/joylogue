import Foundation

/// Game data from IGDB (plan §2.2). Hides the proxy and caches answers in memory. Throws
/// `UserFacingError`, or `CancellationError` when the caller was cancelled.
nonisolated protocol GameCatalogRepository: Sendable {
    func search(query: String, limit: Int, offset: Int) async throws -> [Game]
    func detail(id: Int) async throws -> GameDetail
    func browseGenre(id: Int, query: String?, limit: Int, offset: Int) async throws -> [Game]
    func browsePlatform(slug: String, query: String?, limit: Int, offset: Int) async throws -> [Game]
    func upcoming(limit: Int, days: Int) async throws -> [Game]
    func recommendations(id: Int, limit: Int) async throws -> [GameRecommendation]
    func playtimes(ids: [Int]) async throws -> [Int: GameDetail.Playtime]
}

/// In-memory TTL cache that mirrors Expo's staleTimes: detail and playtimes 6 h, search and
/// browse 5 min, upcoming and recommendations 15 min.
actor GameCatalogRepositoryImpl: GameCatalogRepository {
    enum TTL {
        static let detail: TimeInterval = 6 * 60 * 60
        static let playtimes: TimeInterval = 6 * 60 * 60
        static let search: TimeInterval = 5 * 60
        static let browse: TimeInterval = 5 * 60
        static let upcoming: TimeInterval = 15 * 60
        static let recommendations: TimeInterval = 15 * 60
    }

    private struct CacheEntry {
        let expiresAt: Date
        let value: any Sendable
    }

    private let service: any IGDBService
    private let now: @Sendable () -> Date
    private var cache: [String: CacheEntry] = [:]

    init(service: any IGDBService, now: @escaping @Sendable () -> Date = { .now }) {
        self.service = service
        self.now = now
    }

    func search(query: String, limit: Int, offset: Int) async throws -> [Game] {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return try await cached("search|\(normalized.lowercased())|\(limit)|\(offset)", ttl: TTL.search) {
            try await $0.search(query: normalized, limit: limit, offset: offset).map(Game.init(dto:))
        }
    }

    func detail(id: Int) async throws -> GameDetail {
        try await cached("detail|\(id)", ttl: TTL.detail) {
            GameDetail(dto: try await $0.game(id: id))
        }
    }

    func browseGenre(id: Int, query: String?, limit: Int, offset: Int) async throws -> [Game] {
        try await cached("genre|\(id)|\(query ?? "")|\(limit)|\(offset)", ttl: TTL.browse) {
            try await $0.genre(id: id, query: query, limit: limit, offset: offset).map(Game.init(dto:))
        }
    }

    func browsePlatform(slug: String, query: String?, limit: Int, offset: Int) async throws -> [Game] {
        try await cached("platform|\(slug)|\(query ?? "")|\(limit)|\(offset)", ttl: TTL.browse) {
            try await $0.platform(slug: slug, query: query, limit: limit, offset: offset).map(Game.init(dto:))
        }
    }

    func upcoming(limit: Int, days: Int) async throws -> [Game] {
        try await cached("upcoming|\(limit)|\(days)", ttl: TTL.upcoming) {
            try await $0.upcoming(limit: limit, days: days).map(Game.init(dto:))
        }
    }

    func recommendations(id: Int, limit: Int) async throws -> [GameRecommendation] {
        try await cached("recommendations|\(id)|\(limit)", ttl: TTL.recommendations) {
            try await $0.recommendations(id: id, limit: limit).map { GameRecommendation(game: Game(dto: $0.game), artworkURL: $0.artworkUrl) }
        }
    }

    func playtimes(ids: [Int]) async throws -> [Int: GameDetail.Playtime] {
        let key = "playtimes|" + ids.sorted().map(String.init).joined(separator: ",")
        return try await cached(key, ttl: TTL.playtimes) {
            let playtimes = try await $0.playtimes(ids: ids)
            return Dictionary(playtimes.map { dto in
                (dto.gameId, GameDetail.Playtime(
                    mainStory: dto.mainStorySeconds.map { .seconds($0) },
                    mainPlusExtras: dto.mainPlusExtrasSeconds.map { .seconds($0) },
                    completionist: dto.completionistSeconds.map { .seconds($0) },
                    submissions: dto.submissions
                ))
            }, uniquingKeysWith: { first, _ in first })
        }
    }

    /// Empties the cache (Settings → Reset demo data, tests).
    func removeAll() {
        cache.removeAll()
    }

    // MARK: - Private

    private func cached<Value: Sendable>(
        _ key: String,
        ttl: TimeInterval,
        load: @Sendable (any IGDBService) async throws -> Value
    ) async throws -> Value {
        if let entry = cache[key], entry.expiresAt > now(), let value = entry.value as? Value {
            return value
        }
        let value: Value
        do {
            value = try await load(service)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if Task.isCancelled { throw CancellationError() }
            throw UserFacingError(error)
        }
        cache[key] = CacheEntry(expiresAt: now().addingTimeInterval(ttl), value: value)
        return value
    }
}
