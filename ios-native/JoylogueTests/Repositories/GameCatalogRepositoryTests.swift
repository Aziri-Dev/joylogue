import Foundation
import Testing
@testable import Joylogue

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
