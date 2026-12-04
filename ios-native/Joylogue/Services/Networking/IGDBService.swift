import Foundation

nonisolated enum IGDBServiceError: Error, Equatable, Sendable {
    case http(HTTPClientError)
    /// The proxy answered with an error envelope.
    case proxy(status: Int, code: String?)
    case notFound
    case decoding
}

/// Game data from the IGDB proxy. Implemented by `IGDBProxyService` and, for UI tests and
/// previews, `FixtureIGDBService`.
nonisolated protocol IGDBService: Sendable {
    func search(query: String, limit: Int, offset: Int) async throws -> [GameDTO]
    func game(id: Int) async throws -> GameDTO
    func genre(id: Int, query: String?, limit: Int, offset: Int) async throws -> [GameDTO]
    func platform(slug: String, query: String?, limit: Int, offset: Int) async throws -> [GameDTO]
    func upcoming(limit: Int, days: Int) async throws -> [GameDTO]
    func recommendations(id: Int, limit: Int) async throws -> [GameRecommendationDTO]
    func playtimes(ids: [Int]) async throws -> [GamePlaytimeDTO]
}
