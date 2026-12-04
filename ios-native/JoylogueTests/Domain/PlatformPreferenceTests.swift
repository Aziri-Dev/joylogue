import Foundation
import Testing
@testable import Joylogue

struct PlatformPreferenceTests {
    @Test(arguments: [
        (PlatformPreference.playstation, "PlayStation 5", true),
        (.playstation, "PS Vita", true),
        (.playstation, "Xbox One", false),
        (.xbox, "Xbox Series X|S", true),
        (.nintendo, "Nintendo Switch 2", true),
        (.nintendo, "Game Boy Advance", true),
        (.pc, "PC (Microsoft Windows)", true),
        (.pc, "Mac", true),
        (.mobile, "iOS", true),
        (.mobile, "Android", true),
        (.mobile, "PC (Microsoft Windows)", false),
    ])
    func `ported regexes match case-insensitively`(preference: PlatformPreference, platform: String, matches: Bool) {
        #expect(preference.matches(platform: platform) == matches)
    }

    @Test func `regexes are ported as-is, including their loose matches`() {
        // Expo's unanchored /nes/i also matches "Genesis"; kept for parity.
        #expect(PlatformPreference.nintendo.matches(platform: "Sega Mega Drive/Genesis"))
    }

    @Test func `score counts matching preferences once each`() {
        let platforms = ["PlayStation 5", "PlayStation 4", "Xbox Series X|S"]
        #expect(PlatformPreference.score(platforms: platforms, preferences: [.playstation, .xbox, .mobile]) == 2)
        #expect(PlatformPreference.score(platforms: platforms, preferences: []) == 0)
    }

    @Test func `ranking is stable and keeps API order for ties`() {
        let games = [
            Game(id: 1, name: "PC only", platforms: ["Linux"]),
            Game(id: 2, name: "Xbox", platforms: ["Xbox One"]),
            Game(id: 3, name: "PC too", platforms: ["Steam"]),
            Game(id: 4, name: "Xbox too", platforms: ["Xbox 360"]),
        ]
        #expect(PlatformPreference.rank(games, by: [.xbox]).map(\.id) == [2, 4, 1, 3])
        #expect(PlatformPreference.rank(games, by: []).map(\.id) == [1, 2, 3, 4])
    }

    @Test func `ids match Expo`() {
        #expect(PlatformPreference.allCases.map(\.rawValue) == ["playstation", "xbox", "switch", "pc", "mobile"])
    }
}
