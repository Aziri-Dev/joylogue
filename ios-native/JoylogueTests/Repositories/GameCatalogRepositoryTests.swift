import Foundation
import Synchronization
import Testing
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

struct GameCatalogRepositoryTests {
    private let service = CountingIGDBService()
    private let clock = TestClock()

    private var repository: GameCatalogRepositoryImpl {
        GameCatalogRepositoryImpl(service: service, now: clock.now)
    }

    @Test func `search maps DTOs to games`() async throws {
        let games = try await repository.search(query: "hades", limit: 12, offset: 0)
        #expect(games.first?.name == "Hades")
        #expect(games.first?.releaseDate != nil)
    }

    @Test func `search is cached for 5 minutes per normalized query`() async throws {
        let repository = repository
        _ = try await repository.search(query: "hades", limit: 12, offset: 0)
        _ = try await repository.search(query: " Hades ", limit: 12, offset: 0)
        #expect(service.calls("search") == 1)
        clock.advance(by: 4 * 60 + 59)
        _ = try await repository.search(query: "hades", limit: 12, offset: 0)
        #expect(service.calls("search") == 1)
        clock.advance(by: 2)
        _ = try await repository.search(query: "hades", limit: 12, offset: 0)
        #expect(service.calls("search") == 2)
        _ = try await repository.search(query: "hades", limit: 12, offset: 12)
        #expect(service.calls("search") == 3)
    }

    enum Endpoint: String, CaseIterable, Sendable {
        case game, playtimes, upcoming, recommendations, genre

        /// The Expo staleTime for this endpoint.
        var expectedTTL: TimeInterval {
            switch self {
            case .game, .playtimes: 6 * 3_600
            case .upcoming, .recommendations: 15 * 60
            case .genre: 5 * 60
            }
        }

        var ttl: TimeInterval {
            switch self {
            case .game: GameCatalogRepositoryImpl.TTL.detail
            case .playtimes: GameCatalogRepositoryImpl.TTL.playtimes
            case .upcoming: GameCatalogRepositoryImpl.TTL.upcoming
            case .recommendations: GameCatalogRepositoryImpl.TTL.recommendations
            case .genre: GameCatalogRepositoryImpl.TTL.browse
            }
        }

        func call(_ repository: GameCatalogRepositoryImpl) async throws {
            switch self {
            case .game: _ = try await repository.detail(id: 113112)
            case .playtimes: _ = try await repository.playtimes(ids: [113112])
            case .upcoming: _ = try await repository.upcoming(limit: 8, days: 365)
            case .recommendations: _ = try await repository.recommendations(id: 113112, limit: 5)
            case .genre: _ = try await repository.browseGenre(id: 31, query: nil, limit: 12, offset: 0)
            }
        }
    }

    @Test(arguments: Endpoint.allCases)
    func `each endpoint expires after its TTL`(endpoint: Endpoint) async throws {
        #expect(endpoint.ttl == endpoint.expectedTTL)
        let repository = repository
        try await endpoint.call(repository)
        clock.advance(by: endpoint.ttl - 1)
        try await endpoint.call(repository)
        #expect(service.calls(endpoint.rawValue) == 1)
        clock.advance(by: 2)
        try await endpoint.call(repository)
        #expect(service.calls(endpoint.rawValue) == 2)
    }

    @Test(arguments: [
        (IGDBServiceError.http(.offline), UserFacingError.offline),
        (.http(.timeout), .timeout),
        (.proxy(status: 429, code: "rate_limited"), .rateLimited),
        (.notFound, .notFound),
        (.decoding, .server),
    ])
    func `maps errors to UserFacingError and does not cache them`(error: IGDBServiceError, expected: UserFacingError) async throws {
        let repository = repository
        service.fail(with: error)
        await #expect(throws: expected) { try await repository.detail(id: 113112) }
        service.fail(with: nil)
        #expect(try await repository.detail(id: 113112).game.name == "Hades")
        #expect(service.calls("game") == 2)
    }

    @Test func `detail maps media, people and playtime`() async throws {
        let detail = try await repository.detail(id: 113112)
        #expect(detail.developers == ["Supergiant Games"])
        #expect(!detail.screenshots.isEmpty)
        #expect(detail.playtime?.mainStory == .seconds(139_240))
    }
}

struct PreferencesRepositoryTests {
    @Test func `stores onboarding and platforms in UserDefaults`() throws {
        let suite = "test.preferences.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = UserDefaultsPreferencesRepository(defaults: defaults)
        #expect(preferences.onboardingStatus == .notStarted)
        preferences.onboardingStatus = .skipped
        preferences.selectedPlatforms = [.pc, .playstation, .pc]
        let reloaded = UserDefaultsPreferencesRepository(defaults: defaults)
        #expect(reloaded.onboardingStatus == .skipped)
        #expect(reloaded.onboardingStatus.isFinished)
        #expect(reloaded.selectedPlatforms == [.playstation, .pc])
        reloaded.reset()
        #expect(preferences.onboardingStatus == .notStarted)
        #expect(preferences.selectedPlatforms.isEmpty)
    }
}
