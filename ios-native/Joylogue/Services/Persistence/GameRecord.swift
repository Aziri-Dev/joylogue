import Foundation
import SwiftData

/// `games` table (plan §2.3). One record per IGDB game; deleting it cascades to its backlog item.
@Model
final class GameRecord {
    #Unique<GameRecord>([\.igdbId])

    var igdbId: Int
    var name: String
    var slug: String?
    var summary: String?
    var releaseDate: Date?
    var coverURL: URL?
    var platforms: [String]
    var genres: [String]
    var gameModes: [String]
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \BacklogItemRecord.game)
    var backlogItem: BacklogItemRecord?

    init(game: Game, updatedAt: Date) {
        igdbId = game.id
        name = game.name
        slug = game.slug
        summary = game.summary
        releaseDate = game.releaseDate
        coverURL = game.coverURL
        platforms = game.platforms
        genres = game.genres
        gameModes = game.gameModes
        self.updatedAt = updatedAt
    }

    /// Upsert: refreshes the metadata from a newer fetch. Empty values never erase known ones.
    func update(from game: Game, at date: Date) {
        name = game.name
        slug = game.slug ?? slug
        summary = game.summary ?? summary
        releaseDate = game.releaseDate ?? releaseDate
        coverURL = game.coverURL ?? coverURL
        if !game.platforms.isEmpty { platforms = game.platforms }
        if !game.genres.isEmpty { genres = game.genres }
        if !game.gameModes.isEmpty { gameModes = game.gameModes }
        updatedAt = date
    }

    var game: Game {
        Game(
            id: igdbId,
            name: name,
            slug: slug,
            summary: summary,
            releaseDate: releaseDate,
            coverURL: coverURL,
            platforms: platforms,
            genres: genres,
            gameModes: gameModes
        )
    }
}
