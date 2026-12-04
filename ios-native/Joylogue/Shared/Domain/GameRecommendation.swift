import Foundation

/// A game similar to one the player liked (`/recommendations/:id`), with landscape artwork when
/// IGDB has some.
nonisolated struct GameRecommendation: Identifiable, Hashable, Sendable {
    let game: Game
    /// Landscape artwork (`t_720p`) or a screenshot; `nil` falls back to the cover.
    let artworkURL: URL?

    var id: Int { game.id }
}
