import Foundation
import Testing
@testable import Joylogue

/// Every fixture recorded from the proxy decodes into the app's DTOs.
struct FixtureDecodingTests {
    @Test func `search decodes`() throws {
        let response = try Fixtures.decode(.search, as: GamesResponseDTO.self)
        #expect(response.games.count == 5)
        let hades = try #require(response.games.first { $0.id == 113112 })
        #expect(hades.name == "Hades")
        #expect(hades.releaseDate == "2020-09-17")
        #expect(hades.coverUrl?.absoluteString.contains("t_cover_big") == true)
        #expect(!hades.platforms.isEmpty)
        #expect(hades.estimatedPlaytime == nil)
    }

    @Test func `game detail decodes with playtime, media and websites`() throws {
        let game = try Fixtures.decode(.gameDetail, as: GameDTO.self)
        #expect(game.id == 113112)
        #expect(game.estimatedPlaytime?.mainStorySeconds == 139240)
        #expect(game.estimatedPlaytime?.submissions == 13)
        #expect(game.screenshots?.isEmpty == false)
        #expect(game.trailerVideoId == "YZZFlcE0fWE")
        #expect(game.trailerUrl == URL(string: "https://www.youtube.com/watch?v=YZZFlcE0fWE"))
        #expect(game.developers?.contains("Supergiant Games") == true)
        #expect(game.websites?.isEmpty == false)
        #expect(game.releaseDay != nil)
    }

    @Test func `upcoming decodes`() throws {
        let response = try Fixtures.decode(.upcoming, as: GamesResponseDTO.self)
        #expect(response.games.count == 8)
        #expect(response.games.allSatisfy { $0.coverUrl != nil })
    }

    @Test func `recommendations decode flat artwork`() throws {
        let response = try Fixtures.decode(.recommendations, as: RecommendationsResponseDTO.self)
        #expect(response.games.count == 5)
        #expect(response.games.allSatisfy { !$0.game.name.isEmpty })
        #expect(response.games.contains { $0.artworkUrl?.absoluteString.contains("t_720p") == true })
    }

    @Test func `playtimes decode`() throws {
        let response = try Fixtures.decode(.playtimes, as: PlaytimesResponseDTO.self)
        #expect(Set(response.playtimes.map(\.gameId)) == [113112, 1942, 119133])
        #expect(response.playtimes.allSatisfy { $0.submissions > 0 })
    }

    @Test func `genre decodes`() throws {
        let response = try Fixtures.decode(.genre, as: GamesResponseDTO.self)
        #expect(response.games.count == 4)
    }

    @Test func `error envelope decodes`() throws {
        let error = try Fixtures.decode(.errorBadRequest, as: ProxyErrorDTO.self)
        #expect(error == ProxyErrorDTO(error: "A search query is required", code: "bad_request"))
    }

    @Test func `recommendation round-trips through JSON`() throws {
        let original = try Fixtures.decode(.recommendations, as: RecommendationsResponseDTO.self).games[0]
        let decoded = try JSONDecoder().decode(GameRecommendationDTO.self, from: JSONEncoder().encode(original))
        #expect(decoded == original)
    }

    @Test(arguments: Fixtures.Name.allCases)
    func `fixture is bundled in the app for -stubNetwork`(name: Fixtures.Name) throws {
        #expect(Bundle.main.url(forResource: name.rawValue, withExtension: "json", subdirectory: "Fixtures") != nil)
    }
}
