import Foundation

/// The proxy's allowlisted GET routes (plan §2.4). The app never sends Apicalypse.
nonisolated enum IGDBEndpoint: Equatable, Sendable {
    case search(query: String, limit: Int, offset: Int)
    case game(id: Int)
    case genre(id: Int, query: String?, limit: Int, offset: Int)
    case platform(slug: String, query: String?, limit: Int, offset: Int)
    case upcoming(limit: Int, days: Int)
    case recommendations(id: Int, limit: Int)
    case playtimes(ids: [Int])

    var path: String {
        switch self {
        case .search: "search"
        case .game(let id): "games/\(id)"
        case .genre(let id, _, _, _): "genre/\(id)"
        case .platform(let slug, _, _, _): "platform/\(slug)"
        case .upcoming: "upcoming"
        case .recommendations(let id, _): "recommendations/\(id)"
        case .playtimes: "playtimes"
        }
    }

    var queryItems: [URLQueryItem] {
        func browse(_ query: String?, _ limit: Int, _ offset: Int) -> [URLQueryItem] {
            var items = [URLQueryItem(name: "limit", value: "\(limit)"), URLQueryItem(name: "offset", value: "\(offset)")]
            if let query, !query.isEmpty { items.insert(URLQueryItem(name: "q", value: query), at: 0) }
            return items
        }
        switch self {
        case .search(let query, let limit, let offset):
            return browse(query, limit, offset)
        case .game:
            return []
        case .genre(_, let query, let limit, let offset), .platform(_, let query, let limit, let offset):
            return browse(query, limit, offset)
        case .upcoming(let limit, let days):
            return [URLQueryItem(name: "limit", value: "\(limit)"), URLQueryItem(name: "days", value: "\(days)")]
        case .recommendations(_, let limit):
            return [URLQueryItem(name: "limit", value: "\(limit)")]
        case .playtimes(let ids):
            return [URLQueryItem(name: "ids", value: ids.map(String.init).joined(separator: ","))]
        }
    }

    func url(relativeTo base: URL) -> URL {
        var url = base.appending(path: path)
        if !queryItems.isEmpty { url.append(queryItems: queryItems) }
        return url
    }
}
