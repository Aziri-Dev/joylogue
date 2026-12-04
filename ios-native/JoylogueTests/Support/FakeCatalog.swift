import Foundation
import Synchronization
@testable import Joylogue

/// A scripted `GameCatalogRepository`: pages by offset, an optional failure, and a log of calls.
nonisolated final class FakeCatalog: GameCatalogRepository {
    private struct State {
        var pages: [Int: [Game]] = [:]
        var detail: GameDetail?
        var failure: UserFacingError?
        var searches: [(query: String, offset: Int)] = []
    }

    private let state = Mutex(State())

    init(pages: [Int: [Game]] = [:], detail: GameDetail? = nil) {
        state.withLock {
            $0.pages = pages
            $0.detail = detail
        }
    }

    var searches: [(query: String, offset: Int)] { state.withLock { $0.searches } }
    var searchedQueries: [String] { searches.map(\.query) }

    func fail(with error: UserFacingError?) { state.withLock { $0.failure = error } }

    func search(query: String, limit: Int, offset: Int) async throws -> [Game] {
        let (pages, failure) = state.withLock { state in
            state.searches.append((query, offset))
            return (state.pages, state.failure)
        }
        if let failure { throw failure }
        return pages[offset] ?? []
    }

    func detail(id: Int) async throws -> GameDetail {
        let (detail, failure) = state.withLock { ($0.detail, $0.failure) }
        if let failure { throw failure }
        guard let detail, detail.game.id == id else { throw UserFacingError.notFound }
        return detail
    }

    func browseGenre(id: Int, query: String?, limit: Int, offset: Int) async throws -> [Game] { [] }
    func browsePlatform(slug: String, query: String?, limit: Int, offset: Int) async throws -> [Game] { [] }
    func upcoming(limit: Int, days: Int) async throws -> [Game] { [] }
    func recommendations(id: Int, limit: Int) async throws -> [Game] { [] }
    func playtimes(ids: [Int]) async throws -> [Int: GameDetail.Playtime] { [:] }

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
