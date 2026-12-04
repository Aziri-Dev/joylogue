import Foundation
import Testing
@testable import Joylogue

struct IGDBProxyServiceTests {
    private func service(_ base: URL, apiKey: String = "eyJpublic", bearer: Bool = true) -> IGDBProxyService {
        IGDBProxyService(
            baseURL: base,
            apiKey: apiKey,
            sendsBearer: bearer,
            client: HTTPClient(session: StubURLProtocol.session(), sleep: { _ in })
        )
    }

    @Test func `sends apikey and Bearer for a legacy JWT key`() async throws {
        let base = StubURLProtocol.register([StubURLProtocol.Reply(body: try Fixtures.data(.search))])
        let games = try await service(base).search(query: "hades", limit: 3, offset: 0)
        #expect(games.count == 5)
        let request = try #require(StubURLProtocol.requests(for: base).first)
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "apikey") == "eyJpublic")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer eyJpublic")
        let url = try #require(request.url)
        #expect(url.path() == "/functions/v1/igdb-dev/search")
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(items.contains(URLQueryItem(name: "q", value: "hades")))
        #expect(items.contains(URLQueryItem(name: "limit", value: "3")))
    }

    @Test func `publishable keys are sent only as apikey`() async throws {
        let base = StubURLProtocol.register([StubURLProtocol.Reply(body: try Fixtures.data(.search))])
        _ = try await service(base, apiKey: "sb_publishable_x", bearer: false).search(query: "a", limit: 1, offset: 0)
        let request = try #require(StubURLProtocol.requests(for: base).first)
        #expect(request.value(forHTTPHeaderField: "apikey") == "sb_publishable_x")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func `decodes every endpoint`() async throws {
        let base = StubURLProtocol.register([
            StubURLProtocol.Reply(body: try Fixtures.data(.gameDetail)),
            StubURLProtocol.Reply(body: try Fixtures.data(.upcoming)),
            StubURLProtocol.Reply(body: try Fixtures.data(.recommendations)),
            StubURLProtocol.Reply(body: try Fixtures.data(.playtimes)),
        ])
        let service = service(base)
        #expect(try await service.game(id: 113112).name == "Hades")
        #expect(try await service.upcoming(limit: 8, days: 365).count == 8)
        #expect(try await service.recommendations(id: 113112, limit: 5).count == 5)
        #expect(try await service.playtimes(ids: [113112, 1942, 119133]).count == 3)
        let paths = StubURLProtocol.requests(for: base).compactMap { $0.url?.path() }
        #expect(paths == [
            "/functions/v1/igdb-dev/games/113112",
            "/functions/v1/igdb-dev/upcoming",
            "/functions/v1/igdb-dev/recommendations/113112",
            "/functions/v1/igdb-dev/playtimes",
        ])
    }

    @Test func `maps 404 to notFound and other errors to proxy errors`() async throws {
        let notFound = StubURLProtocol.register([.json(#"{"error":"Game not found","code":"not_found"}"#, status: 404)])
        await #expect(throws: IGDBServiceError.notFound) { try await service(notFound).game(id: 1) }

        let badRequest = StubURLProtocol.register([.json(#"{"error":"x","code":"bad_request"}"#, status: 400)])
        await #expect(throws: IGDBServiceError.proxy(status: 400, code: nil)) {
            try await service(badRequest).search(query: "", limit: 1, offset: 0)
        }
    }

    @Test func `malformed JSON is a decoding error`() async throws {
        let base = StubURLProtocol.register([.json("not json")])
        await #expect(throws: IGDBServiceError.decoding) { try await service(base).upcoming(limit: 1, days: 30) }
    }

    @Test func `empty playtime ids skip the request`() async throws {
        let base = StubURLProtocol.register([.json("{}")])
        #expect(try await service(base).playtimes(ids: []).isEmpty)
        #expect(StubURLProtocol.requests(for: base).isEmpty)
    }

    @Test(arguments: [
        (IGDBEndpoint.genre(id: 31, query: nil, limit: 12, offset: 0), "genre/31", "limit=12&offset=0"),
        (.platform(slug: "xbox", query: "halo", limit: 5, offset: 10), "platform/xbox", "q=halo&limit=5&offset=10"),
        (.upcoming(limit: 12, days: 365), "upcoming", "limit=12&days=365"),
        (.playtimes(ids: [1, 2]), "playtimes", "ids=1,2"),
    ])
    func `builds endpoint URLs`(endpoint: IGDBEndpoint, path: String, query: String) {
        let url = endpoint.url(relativeTo: URL(string: "https://x.supabase.co/functions/v1/igdb")!)
        #expect(url.path() == "/functions/v1/igdb/\(path)")
        #expect(url.query(percentEncoded: false) == query)
    }
}
