import Foundation

// Wire types matching `lib/igdb.ts` (GameSearchResult, GameRecommendation, GamePlaytime).
// Repositories map these to domain types; views never see DTOs.

nonisolated struct GameWebsiteDTO: Codable, Hashable, Sendable {
    let type: String
    let url: URL
}

nonisolated struct EstimatedPlaytimeDTO: Codable, Hashable, Sendable {
    let completionistSeconds: Int?
    let mainPlusExtrasSeconds: Int?
    let mainStorySeconds: Int?
    let submissions: Int
}

nonisolated struct GameDTO: Codable, Hashable, Sendable, Identifiable {
    let id: Int
    let name: String
    let slug: String?
    let summary: String?
    /// `YYYY-MM-DD` (UTC), see `releaseDay`.
    let releaseDate: String?
    /// IGDB URL at `t_cover_big`; resize with `IGDBImage`.
    let coverUrl: URL?
    let platforms: [String]
    let genres: [String]
    let gameModes: [String]
    let screenshots: [URL]?
    let trailerUrl: URL?
    let trailerVideoId: String?
    let developers: [String]?
    let publishers: [String]?
    let websites: [GameWebsiteDTO]?
    /// Only present on `/games/:id`.
    let estimatedPlaytime: EstimatedPlaytimeDTO?

    /// `releaseDate` as a calendar day in UTC.
    var releaseDay: Date? {
        guard let releaseDate else { return nil }
        return try? Date(releaseDate, strategy: Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day())
    }
}

/// `GameSearchResult & { artworkUrl }`: decoded from the same flat object.
nonisolated struct GameRecommendationDTO: Codable, Hashable, Sendable, Identifiable {
    let game: GameDTO
    /// Landscape artwork (`t_720p`) or a screenshot (`t_screenshot_big`).
    let artworkUrl: URL?

    var id: Int { game.id }

    private enum CodingKeys: String, CodingKey { case artworkUrl }

    init(game: GameDTO, artworkUrl: URL?) {
        self.game = game
        self.artworkUrl = artworkUrl
    }

    init(from decoder: any Decoder) throws {
        game = try GameDTO(from: decoder)
        artworkUrl = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(URL.self, forKey: .artworkUrl)
    }

    func encode(to encoder: any Encoder) throws {
        try game.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(artworkUrl, forKey: .artworkUrl)
    }
}

nonisolated struct GamePlaytimeDTO: Codable, Hashable, Sendable {
    let completionistSeconds: Int?
    let gameId: Int
    let mainPlusExtrasSeconds: Int?
    let mainStorySeconds: Int?
    let submissions: Int
}

nonisolated struct GamesResponseDTO: Codable, Sendable {
    let games: [GameDTO]
}

nonisolated struct RecommendationsResponseDTO: Codable, Sendable {
    let games: [GameRecommendationDTO]
}

nonisolated struct PlaytimesResponseDTO: Codable, Sendable {
    let playtimes: [GamePlaytimeDTO]
}

/// `{ "error": string, "code": "bad_request|not_found|rate_limited|upstream_timeout|upstream_error|…" }`
nonisolated struct ProxyErrorDTO: Codable, Equatable, Sendable {
    let error: String
    let code: String?
}
