import Foundation
import Synchronization
@testable import Joylogue

/// A scripted `GameCatalogRepository`: pages by offset, an optional failure, and a log of calls.
nonisolated final class FakeCatalog: GameCatalogRepository {
    private struct State {
        var pages: [Int: [Game]] = [:]
        /// Results for one query (lower-cased), before `pages`.
        var resultsByQuery: [String: [Game]] = [:]
        var detail: GameDetail?
        var failure: UserFacingError?
        var searches: [(query: String, offset: Int)] = []
        var upcoming: [Game] = []
        var recommendations: [GameRecommendation] = []
        var playtimes: [Int: GameDetail.Playtime] = [:]
        var browse: [Game] = []
        var requestedPlaytimeIDs: [[Int]] = []
        var recommendationSeeds: [Int] = []
    }

    private let state = Mutex(State())

    init(
        pages: [Int: [Game]] = [:],
        detail: GameDetail? = nil,
        upcoming: [Game] = [],
        recommendations: [GameRecommendation] = [],
        playtimes: [Int: GameDetail.Playtime] = [:],
        browse: [Game] = []
    ) {
        state.withLock {
            $0.pages = pages
            $0.detail = detail
            $0.upcoming = upcoming
            $0.recommendations = recommendations
            $0.playtimes = playtimes
            $0.browse = browse
        }
    }

    var searches: [(query: String, offset: Int)] { state.withLock { $0.searches } }
    var searchedQueries: [String] { searches.map(\.query) }
    var requestedPlaytimeIDs: [[Int]] { state.withLock { $0.requestedPlaytimeIDs } }
    var recommendationSeeds: [Int] { state.withLock { $0.recommendationSeeds } }

    func fail(with error: UserFacingError?) { state.withLock { $0.failure = error } }

    /// Answers `query` (any case, any offset) with `games`.
    func setResults(_ games: [Game], for query: String) { state.withLock { $0.resultsByQuery[query.lowercased()] = games } }

    func search(query: String, limit: Int, offset: Int) async throws -> [Game] {
        let (pages, byQuery, failure) = state.withLock { state in
            state.searches.append((query, offset))
            return (state.pages, state.resultsByQuery, state.failure)
        }
        if let failure { throw failure }
        if let results = byQuery[query.lowercased()] { return offset == 0 ? results : [] }
        return pages[offset] ?? []
    }

    func detail(id: Int) async throws -> GameDetail {
        let (detail, failure) = state.withLock { ($0.detail, $0.failure) }
        if let failure { throw failure }
        guard let detail, detail.game.id == id else { throw UserFacingError.notFound }
        return detail
    }

    func browseGenre(id: Int, query: String?, limit: Int, offset: Int) async throws -> [Game] {
        try page(of: \.browse, limit: limit, offset: offset)
    }

    func browsePlatform(slug: String, query: String?, limit: Int, offset: Int) async throws -> [Game] {
        try page(of: \.browse, limit: limit, offset: offset)
    }

    func upcoming(limit: Int, days: Int) async throws -> [Game] {
        try page(of: \.upcoming, limit: limit, offset: 0)
    }

    func recommendations(id: Int, limit: Int) async throws -> [GameRecommendation] {
        let (items, failure) = state.withLock { state in
            state.recommendationSeeds.append(id)
            return (state.recommendations, state.failure)
        }
        if let failure { throw failure }
        return Array(items.prefix(limit))
    }

    func playtimes(ids: [Int]) async throws -> [Int: GameDetail.Playtime] {
        let (playtimes, failure) = state.withLock { state in
            state.requestedPlaytimeIDs.append(ids)
            return (state.playtimes, state.failure)
        }
        if let failure { throw failure }
        return playtimes.filter { ids.contains($0.key) }
    }

    private func page(of keyPath: KeyPath<State, [Game]>, limit: Int, offset: Int) throws -> [Game] {
        let (games, failure) = state.withLock { ($0[keyPath: keyPath], $0.failure) }
        if let failure { throw failure }
        return Array(games.dropFirst(offset).prefix(limit))
    }

    /// `count` games with ids `start…`, alternating PC and Xbox platforms.
    static func games(_ start: Int, count: Int) -> [Game] {
        (start..<start + count).map { id in
            Game(id: id, name: "Game \(id)", platforms: [id.isMultiple(of: 2) ? "Xbox Series X|S" : "PC (Microsoft Windows)"])
        }
    }
}

/// An in-memory SwiftData library, as the app uses under `-uiTesting`.
@MainActor
func makeLibrary(_ entries: [BacklogEntry] = []) throws -> SwiftDataLibraryRepository {
    let container = ModelContainerFactory.makeInMemory()
    try ModelContainerFactory.seed(entries, into: container)
    return SwiftDataLibraryRepository(modelContainer: container)
}
