import Foundation

/// Answers from JSON fixtures recorded from the proxy (`JoylogueTests/Fixtures`, also copied
/// into the app bundle as `Fixtures/`). Used under `-uiTesting` / `-stubNetwork` and in previews.
nonisolated struct FixtureIGDBService: IGDBService {
    let bundle: Bundle

    init(bundle: Bundle) {
        self.bundle = bundle
    }

    func load<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
        let url = bundle.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")
            ?? bundle.url(forResource: name, withExtension: "json")
        guard let url else { throw IGDBServiceError.notFound }
        do {
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        } catch {
            throw IGDBServiceError.decoding
        }
    }

    func search(query: String, limit: Int, offset: Int) async throws -> [GameDTO] {
        let games = try load("search", as: GamesResponseDTO.self).games
        return Array(games.dropFirst(offset).prefix(limit))
    }

    func game(id: Int) async throws -> GameDTO {
        let detail = try load("game-detail", as: GameDTO.self)
        if detail.id == id { return detail }
        // Any game from a recorded list (deep links such as `game/1942` in UI tests).
        for name in ["search", "genre", "upcoming"] {
            if let match = try load(name, as: GamesResponseDTO.self).games.first(where: { $0.id == id }) {
                return match
            }
        }
        throw IGDBServiceError.notFound
    }

    func genre(id: Int, query: String?, limit: Int, offset: Int) async throws -> [GameDTO] {
        Array(try load("genre", as: GamesResponseDTO.self).games.dropFirst(offset).prefix(limit))
    }

    func platform(slug: String, query: String?, limit: Int, offset: Int) async throws -> [GameDTO] {
        Array(try load("genre", as: GamesResponseDTO.self).games.dropFirst(offset).prefix(limit))
    }

    func upcoming(limit: Int, days: Int) async throws -> [GameDTO] {
        Array(try load("upcoming", as: GamesResponseDTO.self).games.prefix(limit))
    }

    func recommendations(id: Int, limit: Int) async throws -> [GameRecommendationDTO] {
        Array(try load("recommendations", as: RecommendationsResponseDTO.self).games.prefix(limit))
    }

    func playtimes(ids: [Int]) async throws -> [GamePlaytimeDTO] {
        try load("playtimes", as: PlaytimesResponseDTO.self).playtimes.filter { ids.contains($0.gameId) }
    }
}
