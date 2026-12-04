import Foundation

/// Where a game was saved from (plan §1.1 #11, #28). Raw values match the Expo filter ids.
nonisolated enum GameSourceKind: String, CaseIterable, Hashable, Sendable, Identifiable {
    case tiktok
    case youtube
    case instagram
    case otherLink = "other-link"
    case manual

    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .tiktok: "TikTok"
        case .youtube: "YouTube"
        case .instagram: "Instagram"
        case .otherLink: "Other links"
        case .manual: "Added manually"
        }
    }
}

/// A validated source link with a display name ("YouTube", or the host without `www.`).
nonisolated struct GameSource: Hashable, Sendable {
    let kind: GameSourceKind
    let name: String
    let url: URL
}

/// One exact-domain matcher for both the source row (`lib/game-source.ts`) and the source filter
/// (`lib/backlog-filters.ts`). A host matches a platform when it equals one of its domains or is
/// a subdomain of one, so `notyoutube.com` is not YouTube (Expo's filter used `includes`).
nonisolated enum SourceClassifier {
    private static let platforms: [(kind: GameSourceKind, name: String, domains: [String])] = [
        (.youtube, "YouTube", ["youtube.com", "youtu.be"]),
        (.tiktok, "TikTok", ["tiktok.com"]),
        (.instagram, "Instagram", ["instagram.com"]),
    ]

    /// `nil` → `.manual`; a link that isn't a valid http(s) URL → `.otherLink`.
    static func kind(for url: URL?) -> GameSourceKind {
        guard let url else { return .manual }
        guard let host = validHost(of: url) else { return .otherLink }
        return platform(forHost: host)?.kind ?? .otherLink
    }

    /// The source row for `url`, or `nil` when there is no valid link.
    static func source(for url: URL?) -> GameSource? {
        guard let url, let host = validHost(of: url) else { return nil }
        if let platform = platform(forHost: host) {
            return GameSource(kind: platform.kind, name: platform.name, url: url)
        }
        let name = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return GameSource(kind: .otherLink, name: name, url: url)
    }

    /// Lower-cased host without a trailing dot, for http(s) URLs without user info.
    static func validHost(of url: URL) -> String? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
              components.user == nil, components.password == nil,
              var host = components.host?.lowercased(), !host.isEmpty
        else { return nil }
        if host.hasSuffix(".") { host.removeLast() }
        return host.isEmpty ? nil : host
    }

    private static func platform(forHost host: String) -> (kind: GameSourceKind, name: String, domains: [String])? {
        platforms.first { platform in
            platform.domains.contains { host == $0 || host.hasSuffix(".\($0)") }
        }
    }
}
