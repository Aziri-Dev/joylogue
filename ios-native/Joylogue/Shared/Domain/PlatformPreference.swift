import Foundation

/// Preferred platforms (plan §1.1 #12, `lib/platform-preferences.ts`). Raw values match Expo's ids.
nonisolated enum PlatformPreference: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case playstation
    case xbox
    case nintendo = "switch"
    case pc
    case mobile

    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .playstation: "PlayStation"
        case .xbox: "Xbox"
        case .nintendo: "Nintendo"
        case .pc: "PC"
        case .mobile: "Mobile"
        }
    }

    var systemImage: String {
        switch self {
        case .playstation, .xbox, .nintendo: "gamecontroller.fill"
        case .pc: "desktopcomputer"
        case .mobile: "iphone"
        }
    }

    /// The Expo regexes, ported as-is (case-insensitive, unanchored).
    var pattern: String {
        switch self {
        case .mobile: "android|ios|iphone|ipad|mobile"
        case .pc: "pc|windows|steam|linux|mac"
        case .playstation: "playstation|ps vita|psp"
        case .nintendo: "nintendo|switch|wii|game boy|gameboy|gamecube|nes|snes|n64|ds"
        case .xbox: "xbox"
        }
    }

    func matches(platform: String) -> Bool {
        platform.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// One point for every preference that matches at least one of `platforms`.
    static func score(platforms: [String], preferences: [PlatformPreference]) -> Int {
        preferences.reduce(0) { score, preference in
            platforms.contains(where: preference.matches(platform:)) ? score + 1 : score
        }
    }

    /// Stable sort by descending score; ties keep their original order.
    static func rank<Item>(_ items: [Item], by preferences: [PlatformPreference], platforms: (Item) -> [String]) -> [Item] {
        guard !preferences.isEmpty else { return items }
        return items.enumerated()
            .map { (offset: $0.offset, item: $0.element, score: score(platforms: platforms($0.element), preferences: preferences)) }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.offset < $1.offset }
            .map(\.item)
    }

    static func rank(_ games: [Game], by preferences: [PlatformPreference]) -> [Game] {
        rank(games, by: preferences, platforms: \.platforms)
    }
}
