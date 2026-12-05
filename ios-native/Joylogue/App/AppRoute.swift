import Foundation

/// Pushed destinations inside a tab's `NavigationStack`.
enum AppRoute: Hashable {
    /// Game detail. `preview` shows the title and cover while the detail loads; `sourceURL` is
    /// kept when the game is saved from there (link import).
    case game(id: Int, preview: Game?, sourceURL: URL? = nil)
    /// "Add from a link". `url` (from `joylogue-swift://add?url=…`) is resolved right away.
    case addFromLink(url: URL?)
    /// A status collection, or every game when `status` is `nil`.
    case collection(status: BacklogStatus?)
    /// "See all" behind a Home rail.
    case feed(HomeFeed)
    case settings
    /// A genre's or platform's games.
    case browse(BrowseTarget)
    /// Every platform.
    case platformList
    /// The badge gallery and one badge.
    case badges
    case badge(BadgeID)
}

/// Sheets presented over the whole app.
enum AppSheet: Hashable, Identifiable {
    case progress(gameID: Int)
    case rating(gameID: Int)
    /// A newly earned badge tier.
    case badgeReveal(BadgeUnlock)

    var id: Self { self }
}
