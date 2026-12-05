import Foundation

/// The outcome of resolving a link to a game (plan §2.7, `GameLinkResolution` in Expo).
nonisolated struct LinkResolution: Codable, Hashable, Sendable {
    enum Status: String, Codable, Hashable, Sendable {
        /// The best candidate's title equals a detected title.
        case matched
        /// Search found games, but none with an exact title: the user picks one.
        case needsConfirmation
        /// No title or no results: fall back to Search.
        case notFound
    }

    var status: Status
    /// The link the game is saved with, on every path.
    var sourceURL: URL
    /// The link's raw title, if one was found.
    var pageTitle: String?
    /// The best extracted name (prefills Search on the fallback).
    var query: String?
    /// Search results, best first.
    var candidates: [Game]

    /// The match when `status == .matched`.
    var match: Game? { status == .matched ? candidates.first : nil }
}
