import Foundation

/// Deep links of the form `joylogue-swift://…` (plan §2.6), handled by `.onOpenURL` in
/// `RootView` and routed by `AppRouter.open(_:)`. Anything that doesn't parse does nothing.
///
/// - `joylogue-swift://game/<id>`: game detail (`id` a positive IGDB id)
/// - `joylogue-swift://backlog` or `…/backlog/<status>`: the Backlog tab, or a status collection
///   (`want-to-play`, `playing`, `completed`, `shelved`, `abandoned`; `wantToPlay` and
///   `want_to_play` are accepted too)
/// - `joylogue-swift://add?url=<http(s) link>`: link import, resolving that link
/// - `joylogue-swift://tonight`: Home with Tonight's Pick
nonisolated enum DeepLink: Hashable, Sendable {
    /// The app's URL scheme (`JLURLScheme` in Info.plist; checked by a unit test).
    static let scheme = "joylogue-swift"

    case game(id: Int)
    /// `nil`: the Backlog tab itself.
    case backlog(status: BacklogStatus?)
    case add(url: URL)
    case tonight

    init?(url: URL, scheme: String = DeepLink.scheme) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == scheme.lowercased()
        else { return nil }
        // `joylogue-swift://game/1942` has host "game" and path "/1942"; also accept the
        // host-less form `joylogue-swift:///game/1942`.
        let parts = ([components.host ?? ""] + components.path.split(separator: "/").map(String.init))
            .map { $0.removingPercentEncoding ?? $0 }
            .filter { !$0.isEmpty }
        guard let route = parts.first?.lowercased() else { return nil }
        let arguments = Array(parts.dropFirst())

        switch route {
        case "game":
            guard arguments.count == 1, let id = Int(arguments[0]), id > 0 else { return nil }
            self = .game(id: id)
        case "backlog":
            switch arguments.count {
            case 0: self = .backlog(status: nil)
            case 1:
                guard let status = Self.status(named: arguments[0]) else { return nil }
                self = .backlog(status: status)
            default: return nil
            }
        case "add":
            guard arguments.isEmpty,
                  let raw = components.queryItems?.first(where: { $0.name == "url" })?.value,
                  let link = LinkInput.normalizedURL(from: raw)
            else { return nil }
            self = .add(url: link)
        case "tonight":
            guard arguments.isEmpty else { return nil }
            self = .tonight
        default:
            return nil
        }
    }

    /// The link as a URL (used in shared cards' text).
    var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        switch self {
        case .game(let id):
            components.host = "game"
            components.path = "/\(id)"
        case .backlog(let status):
            components.host = "backlog"
            if let status { components.path = "/\(status.rawValue)" }
        case .add(let link):
            components.host = "add"
            components.queryItems = [URLQueryItem(name: "url", value: link.absoluteString)]
        case .tonight:
            components.host = "tonight"
        }
        // Every component above is valid, so this never fails.
        return components.url ?? URL(string: "\(Self.scheme)://")!
    }

    /// Matches raw values case-insensitively, ignoring `-` and `_` (`wantToPlay`, `want_to_play`).
    private static func status(named name: String) -> BacklogStatus? {
        func key(_ value: String) -> String {
            value.lowercased().filter { $0 != "-" && $0 != "_" }
        }
        return BacklogStatus.allCases.first { key($0.rawValue) == key(name) }
    }
}
