import Foundation
import Synchronization
@testable import Joylogue

/// Counts calls and can be told to fail. Answers from the recorded fixtures.
nonisolated final class CountingIGDBService: IGDBService {
    private let fixtures = FixtureIGDBService(bundle: Fixtures.bundle)
    private let state = Mutex<(calls: [String: Int], failure: IGDBServiceError?)>(([:], nil))

    func calls(_ name: String) -> Int { state.withLock { $0.calls[name, default: 0] } }
    func fail(with error: IGDBServiceError?) { state.withLock { $0.failure = error } }

    private func record(_ name: String) throws {
        let failure = state.withLock { state -> IGDBServiceError? in
            state.calls[name, default: 0] += 1
            return state.failure
        }
        if let failure { throw failure }
    }

    func search(query: String, limit: Int, offset: Int) async throws -> [GameDTO] {
        try record("search"); return try await fixtures.search(query: query, limit: limit, offset: offset)
    }
    func game(id: Int) async throws -> GameDTO { try record("game"); return try await fixtures.game(id: id) }
    func genre(id: Int, query: String?, limit: Int, offset: Int) async throws -> [GameDTO] {
        try record("genre"); return try await fixtures.genre(id: id, query: query, limit: limit, offset: offset)
    }
    func platform(slug: String, query: String?, limit: Int, offset: Int) async throws -> [GameDTO] {
        try record("platform"); return try await fixtures.platform(slug: slug, query: query, limit: limit, offset: offset)
    }
    func upcoming(limit: Int, days: Int) async throws -> [GameDTO] {
        try record("upcoming"); return try await fixtures.upcoming(limit: limit, days: days)
    }
    func recommendations(id: Int, limit: Int) async throws -> [GameRecommendationDTO] {
        try record("recommendations"); return try await fixtures.recommendations(id: id, limit: limit)
    }
    func playtimes(ids: [Int]) async throws -> [GamePlaytimeDTO] {
        try record("playtimes"); return try await fixtures.playtimes(ids: ids)
    }
}

/// A clock the test moves forward by hand.
nonisolated final class TestClock: Sendable {
    private let current = Mutex(Date(timeIntervalSince1970: 1_800_000_000))
    var now: @Sendable () -> Date { { [self] in current.withLock { $0 } } }
    func advance(by seconds: TimeInterval) { current.withLock { $0 = $0.addingTimeInterval(seconds) } }
}
