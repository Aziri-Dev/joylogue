import Foundation
import Observation

/// A game in a feed. Quick wins carry their length.
struct FeedEntry: Identifiable, Equatable {
    let game: Game
    var quickWin: QuickWin?

    var id: Int { game.id }
}

/// "See all" for a Home rail (`components/home-feed-screen.tsx`): the full list, ranked by the
/// preferred platforms, filtered on the device by the search text.
@MainActor
protocol FeedViewModel: AnyObject, Observable {
    var feed: HomeFeed { get }
    var state: LoadState<[FeedEntry]> { get }
    var query: String { get set }
    func load() async
}

extension FeedViewModel {
    /// The loaded entries whose title contains the search text.
    var visible: [FeedEntry] {
        let all = state.value ?? []
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return all }
        return all.filter { $0.game.name.localizedStandardContains(needle) }
    }
}

@MainActor
@Observable
final class FeedViewModelImpl: FeedViewModel {
    static let upcomingLimit = 20
    static let quickWinsLimit = 60

    let feed: HomeFeed
    private(set) var state: LoadState<[FeedEntry]> = .loading
    var query = ""

    @ObservationIgnored private let catalog: any GameCatalogRepository
    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let preferences: any PreferencesRepository

    init(feed: HomeFeed, catalog: any GameCatalogRepository, library: any LibraryRepository, preferences: any PreferencesRepository) {
        self.feed = feed
        self.catalog = catalog
        self.library = library
        self.preferences = preferences
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            let entries = try await entries()
            state = entries.isEmpty ? .empty : .loaded(entries)
        } catch is CancellationError {
            return
        } catch {
            state = .failed(UserFacingError(error))
        }
    }

    private func entries() async throws -> [FeedEntry] {
        let platforms = preferences.selectedPlatforms
        switch feed {
        case .upcoming:
            let games = try await catalog.upcoming(limit: Self.upcomingLimit, days: HomeViewModelImpl.upcomingDays)
            return PlatformPreference.rank(games, by: platforms).map { FeedEntry(game: $0) }
        case .quickWins:
            let candidates = QuickWinsEngine.candidates(from: try await library.entries(), preferences: platforms)
            guard !candidates.isEmpty else { return [] }
            let playtimes = try await catalog.playtimes(ids: candidates.map(\.gameID))
            return QuickWinsEngine.quickWins(candidates: candidates, playtimes: playtimes, limit: Self.quickWinsLimit)
                .map { FeedEntry(game: $0.game, quickWin: $0) }
        }
    }
}

@MainActor
@Observable
final class FeedViewModelPreview: FeedViewModel {
    let feed: HomeFeed
    var state: LoadState<[FeedEntry]>
    var query = ""

    init(feed: HomeFeed = .upcoming, state: LoadState<[FeedEntry]>) {
        self.feed = feed
        self.state = state
    }

    static var upcoming: FeedViewModelPreview {
        FeedViewModelPreview(state: .loaded(PreviewFixtures.searchResults.map { FeedEntry(game: $0) }))
    }

    static var quickWins: FeedViewModelPreview {
        let wins = PreviewFixtures.searchResults.enumerated().map { QuickWin(game: $1, mainStoryHours: Double($0) + 2.5) }
        return FeedViewModelPreview(feed: .quickWins, state: .loaded(wins.map { FeedEntry(game: $0.game, quickWin: $0) }))
    }

    func load() async {}
}
