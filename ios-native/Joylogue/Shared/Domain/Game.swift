import Foundation

/// A game as the app shows it (search rows, covers, backlog). Built from `GameDTO` by the
/// catalog repository or from a `GameRecord` by the library repository.
nonisolated struct Game: Identifiable, Hashable, Codable, Sendable {
    let id: Int
    var name: String
    var slug: String?
    var summary: String?
    /// Release day (UTC midnight).
    var releaseDate: Date?
    /// IGDB cover at any size; resize with `IGDBImage`.
    var coverURL: URL?
    var platforms: [String]
    var genres: [String]
    var gameModes: [String]

    init(
        id: Int,
        name: String,
        slug: String? = nil,
        summary: String? = nil,
        releaseDate: Date? = nil,
        coverURL: URL? = nil,
        platforms: [String] = [],
        genres: [String] = [],
        gameModes: [String] = []
    ) {
        self.id = id
        self.name = name
        self.slug = slug
        self.summary = summary
        self.releaseDate = releaseDate
        self.coverURL = coverURL
        self.platforms = platforms
        self.genres = genres
        self.gameModes = gameModes
    }

    /// Whether the game is already out at `now` (unknown dates count as released).
    func isReleased(at now: Date) -> Bool {
        guard let releaseDate else { return true }
        return releaseDate <= now
    }
}
