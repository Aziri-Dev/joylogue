import Foundation

/// Calls the Supabase `igdb` / `igdb-dev` Edge Function with the public anon key.
nonisolated struct IGDBProxyService: IGDBService {
    let baseURL: URL
    let apiKey: String
    let sendsBearer: Bool
    let client: HTTPClient

    init(configuration: AppConfiguration, client: HTTPClient) {
        self.init(
            baseURL: configuration.igdbProxyURL,
            apiKey: configuration.supabaseAnonKey,
            sendsBearer: configuration.anonKeyIsLegacyJWT,
            client: client
        )
    }

    init(baseURL: URL, apiKey: String, sendsBearer: Bool, client: HTTPClient) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.sendsBearer = sendsBearer
        self.client = client
    }

    func request(for endpoint: IGDBEndpoint) -> URLRequest {
        var request = URLRequest(url: endpoint.url(relativeTo: baseURL))
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(apiKey, forHTTPHeaderField: "apikey")
        if sendsBearer {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    func send<Response: Decodable>(_ endpoint: IGDBEndpoint, as type: Response.Type) async throws -> Response {
        let request = request(for: endpoint)
        let data: Data
        do {
            (data, _) = try await client.data(for: request)
        } catch HTTPClientError.status(let status) {
            throw status == 404 ? IGDBServiceError.notFound : IGDBServiceError.proxy(status: status, code: nil)
        } catch let error as HTTPClientError {
            throw IGDBServiceError.http(error)
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw IGDBServiceError.decoding
        }
    }

    func search(query: String, limit: Int, offset: Int) async throws -> [GameDTO] {
        try await send(.search(query: query, limit: limit, offset: offset), as: GamesResponseDTO.self).games
    }

    func game(id: Int) async throws -> GameDTO {
        try await send(.game(id: id), as: GameDTO.self)
    }

    func genre(id: Int, query: String?, limit: Int, offset: Int) async throws -> [GameDTO] {
        try await send(.genre(id: id, query: query, limit: limit, offset: offset), as: GamesResponseDTO.self).games
    }

    func platform(slug: String, query: String?, limit: Int, offset: Int) async throws -> [GameDTO] {
        try await send(.platform(slug: slug, query: query, limit: limit, offset: offset), as: GamesResponseDTO.self).games
    }

    func upcoming(limit: Int, days: Int) async throws -> [GameDTO] {
        try await send(.upcoming(limit: limit, days: days), as: GamesResponseDTO.self).games
    }

    func recommendations(id: Int, limit: Int) async throws -> [GameRecommendationDTO] {
        try await send(.recommendations(id: id, limit: limit), as: RecommendationsResponseDTO.self).games
    }

    func playtimes(ids: [Int]) async throws -> [GamePlaytimeDTO] {
        guard !ids.isEmpty else { return [] }
        return try await send(.playtimes(ids: ids), as: PlaytimesResponseDTO.self).playtimes
    }
}
