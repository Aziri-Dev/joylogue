import Foundation

/// An IGDB genre the proxy allows (`constants/game-genres.ts`), labelled with its Expo key.
struct BrowseGenre: Identifiable, Hashable {
    let id: Int
    let key: String

    var label: LocalizedStringResource { LocalizedStringResource(stringLiteral: key) }
}

/// A platform (or family) the proxy allows (`constants/game-platforms.ts`). Brand names are shown
/// as they are; "Mobile", "Retro" and "Web browser" are translated.
struct BrowsePlatform: Identifiable, Hashable {
    let slug: String
    let name: String
    var isTranslated = false
    let systemImage: String

    var id: String { slug }

    var label: LocalizedStringResource {
        LocalizedStringResource(stringLiteral: name)
    }
}

struct BrowsePlatformSection: Identifiable, Hashable {
    let title: LocalizedStringResource
    let platforms: [BrowsePlatform]

    var id: String { platforms.first?.slug ?? "" }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.platforms == rhs.platforms }
    func hash(into hasher: inout Hasher) { hasher.combine(platforms) }
}

/// Where a browse list comes from.
enum BrowseTarget: Hashable {
    case genre(BrowseGenre)
    case platform(BrowsePlatform)

    var title: LocalizedStringResource {
        switch self {
        case .genre(let genre): genre.label
        case .platform(let platform): platform.label
        }
    }
}

/// The browse catalog: 23 genres, 6 featured platforms and the full platform list. Every slug is
/// on the proxy's allowlist (`supabase/functions/_shared/catalog.ts`).
enum BrowseCatalog {
    static let genres: [BrowseGenre] = [
        (2, "point-and-click"), (4, "fighting"), (5, "shooter"), (7, "music"), (8, "platform"), (9, "puzzle"),
        (10, "racing"), (11, "rts"), (12, "rpg"), (13, "simulator"), (14, "sport"), (15, "strategy"),
        (16, "turn-based-strategy"), (24, "tactical"), (25, "hack-and-slash"), (26, "quiz-trivia"),
        (30, "pinball"), (31, "adventure"), (32, "indie"), (33, "arcade"), (34, "visual-novel"),
        (35, "card-board"), (36, "moba"),
    ].map { BrowseGenre(id: $0.0, key: "genre.\($0.1)") }

    static let featured: [BrowsePlatform] = [
        BrowsePlatform(slug: "playstation", name: "PlayStation", systemImage: "gamecontroller.fill"),
        BrowsePlatform(slug: "xbox", name: "Xbox", systemImage: "gamecontroller.fill"),
        BrowsePlatform(slug: "pc", name: "PC", systemImage: "desktopcomputer"),
        BrowsePlatform(slug: "nintendo", name: "Nintendo", systemImage: "gamecontroller.fill"),
        BrowsePlatform(slug: "mobile", name: "Mobile", isTranslated: true, systemImage: "iphone"),
        BrowsePlatform(slug: "retro", name: "Retro", isTranslated: true, systemImage: "arcade.stick.console"),
    ]

    private static func platforms(_ items: [(String, String)], systemImage: String) -> [BrowsePlatform] {
        items.map { BrowsePlatform(slug: $0.0, name: $0.1, systemImage: systemImage) }
    }

    static let sections: [BrowsePlatformSection] = [
        BrowsePlatformSection(title: "Popular", platforms: featured),
        BrowsePlatformSection(title: "PlayStation", platforms: platforms([
            ("playstation-5", "PlayStation 5"), ("playstation-4", "PlayStation 4"), ("playstation-3", "PlayStation 3"),
            ("playstation-2", "PlayStation 2"), ("playstation-original", "PlayStation"),
            ("playstation-portable", "PSP"), ("playstation-vita", "PlayStation Vita"),
        ], systemImage: "gamecontroller")),
        BrowsePlatformSection(title: "Xbox", platforms: platforms([
            ("xbox-series", "Xbox Series X|S"), ("xbox-one", "Xbox One"), ("xbox-360", "Xbox 360"), ("xbox-original", "Xbox"),
        ], systemImage: "gamecontroller")),
        BrowsePlatformSection(title: "Nintendo", platforms: platforms([
            ("nintendo-switch", "Nintendo Switch"), ("nintendo-wii-u", "Wii U"), ("nintendo-wii", "Wii"),
            ("nintendo-gamecube", "GameCube"), ("nintendo-64", "Nintendo 64"), ("nintendo-3ds", "Nintendo 3DS"),
            ("nintendo-ds", "Nintendo DS"), ("game-boy-advance", "Game Boy Advance"), ("game-boy-color", "Game Boy Color"),
            ("game-boy", "Game Boy"), ("super-nintendo", "Super Nintendo"), ("nintendo-entertainment-system", "NES"),
        ], systemImage: "gamecontroller")),
        BrowsePlatformSection(title: "PC & Mobile", platforms: platforms([
            ("windows", "Windows"), ("mac", "macOS"), ("linux", "Linux"), ("steamos", "SteamOS"),
        ], systemImage: "desktopcomputer") + platforms([("ios", "iOS"), ("android", "Android")], systemImage: "iphone")
            + [BrowsePlatform(slug: "web-browser", name: "Web browser", isTranslated: true, systemImage: "globe")]),
        BrowsePlatformSection(title: "Sega & Retro", platforms: platforms([
            ("dreamcast", "Dreamcast"), ("sega-saturn", "Sega Saturn"), ("sega-genesis", "Genesis / Mega Drive"),
            ("sega-cd", "Sega CD"), ("sega-32x", "Sega 32X"), ("game-gear", "Game Gear"), ("atari-2600", "Atari 2600"),
            ("atari-7800", "Atari 7800"), ("arcade", "Arcade"), ("neo-geo", "Neo Geo AES"), ("3do", "3DO"),
            ("amiga", "Amiga"), ("commodore-64", "Commodore 64"),
        ], systemImage: "arcade.stick.console")),
    ]

    /// Sections filtered by a case- and diacritic-insensitive match on the platform name.
    static func sections(matching query: String) -> [BrowsePlatformSection] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return sections }
        return sections.compactMap { section in
            let matches = section.platforms.filter {
                $0.name.localizedStandardContains(needle) || String(localized: $0.label).localizedStandardContains(needle)
            }
            return matches.isEmpty ? nil : BrowsePlatformSection(title: section.title, platforms: matches)
        }
    }
}
