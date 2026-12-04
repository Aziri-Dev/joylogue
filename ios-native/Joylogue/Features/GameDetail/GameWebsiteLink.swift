import Foundation

/// A row in the detail screen's "Links" section (`game-detail-screen.tsx` website presentations):
/// an IGDB website type mapped to a label, an SF Symbol and a sort priority.
struct GameWebsiteLink: Identifiable, Hashable {
    enum Label: Hashable {
        /// A brand name, shown as is ("Steam").
        case brand(String)
        case officialWebsite, communityWiki, website
    }

    let label: Label
    let systemImage: String
    let priority: Int
    let url: URL

    var id: URL { url }

    /// The host without `www.` ("store.steampowered.com").
    var host: String {
        let host = url.host() ?? url.absoluteString
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    private struct Presentation {
        let label: Label
        let systemImage: String
        let priority: Int
    }

    private static let aliases = [
        "officialwebsite": "official", "communitywiki": "wikia", "appstoreiphone": "iphone",
        "appstoreipad": "ipad", "googleplay": "android", "subreddit": "reddit", "epic": "epicgames",
    ]

    private static let presentations: [String: Presentation] = [
        "official": Presentation(label: .officialWebsite, systemImage: "globe", priority: 0),
        "steam": Presentation(label: .brand("Steam"), systemImage: "cart", priority: 1),
        "iphone": Presentation(label: .brand("App Store"), systemImage: "app.badge", priority: 2),
        "ipad": Presentation(label: .brand("App Store"), systemImage: "app.badge", priority: 2),
        "android": Presentation(label: .brand("Google Play"), systemImage: "cart", priority: 3),
        "epicgames": Presentation(label: .brand("Epic Games Store"), systemImage: "cart", priority: 4),
        "xbox": Presentation(label: .brand("Xbox"), systemImage: "gamecontroller", priority: 4),
        "playstation": Presentation(label: .brand("PlayStation"), systemImage: "gamecontroller", priority: 4),
        "nintendo": Presentation(label: .brand("Nintendo"), systemImage: "gamecontroller", priority: 4),
        "gog": Presentation(label: .brand("GOG"), systemImage: "cart", priority: 5),
        "itch": Presentation(label: .brand("itch.io"), systemImage: "cart", priority: 6),
        "gamejolt": Presentation(label: .brand("Game Jolt"), systemImage: "cart", priority: 6),
        "youtube": Presentation(label: .brand("YouTube"), systemImage: "play.rectangle", priority: 7),
        "twitch": Presentation(label: .brand("Twitch"), systemImage: "dot.radiowaves.left.and.right", priority: 8),
        "discord": Presentation(label: .brand("Discord"), systemImage: "bubble.left.and.bubble.right", priority: 9),
        "meta": Presentation(label: .brand("Meta"), systemImage: "person.2", priority: 9),
        "reddit": Presentation(label: .brand("Reddit"), systemImage: "bubble.left.and.bubble.right", priority: 10),
        "instagram": Presentation(label: .brand("Instagram"), systemImage: "camera", priority: 11),
        "twitter": Presentation(label: .brand("X"), systemImage: "at", priority: 12),
        "bluesky": Presentation(label: .brand("Bluesky"), systemImage: "at", priority: 13),
        "facebook": Presentation(label: .brand("Facebook"), systemImage: "person.2", priority: 14),
        "wikipedia": Presentation(label: .brand("Wikipedia"), systemImage: "book", priority: 15),
        "wikia": Presentation(label: .communityWiki, systemImage: "book.pages", priority: 16),
    ]

    /// Lower-cased, letters and digits only, then aliased ("App Store (iPad)" → "ipad").
    static func key(for type: String) -> String {
        let compact = String(type.lowercased().unicodeScalars.filter(CharacterSet.alphanumerics.contains).map(Character.init))
        return aliases[compact] ?? compact
    }

    init(type: String, url: URL) {
        let presentation = Self.presentations[Self.key(for: type)]
            ?? Presentation(label: .website, systemImage: "link", priority: 99)
        label = presentation.label
        systemImage = presentation.systemImage
        priority = presentation.priority
        self.url = url
    }

    /// http(s) links only, de-duplicated by URL, sorted by priority (stable).
    static func links(for websites: [GameDetail.Website]) -> [GameWebsiteLink] {
        var seen = Set<URL>()
        var links: [(offset: Int, link: GameWebsiteLink)] = []
        for website in websites {
            let scheme = website.url.scheme?.lowercased()
            guard scheme == "http" || scheme == "https", seen.insert(website.url).inserted else { continue }
            links.append((links.count, GameWebsiteLink(type: website.type, url: website.url)))
        }
        links.sort { lhs, rhs in
            lhs.link.priority != rhs.link.priority ? lhs.link.priority < rhs.link.priority : lhs.offset < rhs.offset
        }
        return links.map(\.link)
    }
}
