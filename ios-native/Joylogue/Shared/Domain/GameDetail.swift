import Foundation

/// Everything the detail screen shows about a game (`/games/:id`).
nonisolated struct GameDetail: Hashable, Sendable {
    struct Website: Hashable, Sendable {
        let type: String
        let url: URL
    }

    struct Playtime: Hashable, Sendable {
        let mainStory: Duration?
        let mainPlusExtras: Duration?
        let completionist: Duration?
        let submissions: Int
    }

    var game: Game
    var screenshots: [URL]
    var trailerURL: URL?
    /// YouTube video id of the trailer (for its thumbnail).
    var trailerVideoID: String?
    var developers: [String]
    var publishers: [String]
    var websites: [Website]
    var playtime: Playtime?

    init(
        game: Game,
        screenshots: [URL] = [],
        trailerURL: URL? = nil,
        trailerVideoID: String? = nil,
        developers: [String] = [],
        publishers: [String] = [],
        websites: [Website] = [],
        playtime: Playtime? = nil
    ) {
        self.game = game
        self.screenshots = screenshots
        self.trailerURL = trailerURL
        self.trailerVideoID = trailerVideoID
        self.developers = developers
        self.publishers = publishers
        self.websites = websites
        self.playtime = playtime
    }
}
