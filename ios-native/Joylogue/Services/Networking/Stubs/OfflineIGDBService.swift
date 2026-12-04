import Foundation

/// Fails every request as offline (`-simulateOffline`), so the offline error, Retry and the
/// offline banner can be demoed and screenshotted without unplugging the Mac.
nonisolated struct OfflineIGDBService: IGDBService {
    private func fail<T>() throws -> T { throw IGDBServiceError.http(.offline) }

    func search(query: String, limit: Int, offset: Int) async throws -> [GameDTO] { try fail() }
    func game(id: Int) async throws -> GameDTO { try fail() }
    func genre(id: Int, query: String?, limit: Int, offset: Int) async throws -> [GameDTO] { try fail() }
    func platform(slug: String, query: String?, limit: Int, offset: Int) async throws -> [GameDTO] { try fail() }
    func upcoming(limit: Int, days: Int) async throws -> [GameDTO] { try fail() }
    func recommendations(id: Int, limit: Int) async throws -> [GameRecommendationDTO] { try fail() }
    func playtimes(ids: [Int]) async throws -> [GamePlaytimeDTO] { try fail() }
}
