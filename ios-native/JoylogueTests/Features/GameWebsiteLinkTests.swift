import Foundation
import Testing
@testable import Joylogue

struct GameWebsiteLinkTests {
    private func site(_ type: String, _ url: String) -> GameDetail.Website {
        GameDetail.Website(type: type, url: URL(string: url)!)
    }

    @Test(arguments: [
        ("official website", "official"), ("App Store (iPad)", "ipad"), ("app store (iphone)", "iphone"),
        ("subreddit", "reddit"), ("Epic", "epicgames"), ("community wiki", "wikia"), ("Google Play", "android"),
    ])
    func `normalizes and aliases types`(type: String, key: String) {
        #expect(GameWebsiteLink.key(for: type) == key)
    }

    @Test func `sorts by priority, keeps ties in order, drops duplicates and non-web links`() {
        let links = GameWebsiteLink.links(for: [
            site("twitch", "https://twitch.tv/hades"),
            site("xbox", "https://xbox.com/hades"),
            site("nintendo", "https://nintendo.com/hades"),
            site("official website", "https://www.supergiantgames.com/games/hades"),
            site("steam", "https://store.steampowered.com/app/1145360"),
            site("steam", "https://store.steampowered.com/app/1145360"),
            site("something new", "https://example.com"),
            site("discord", "ftp://discord.gg/x"),
        ])
        #expect(links.map(\.priority) == [0, 1, 4, 4, 8, 99])
        #expect(links.map(\.host) == [
            "supergiantgames.com", "store.steampowered.com", "xbox.com", "nintendo.com", "twitch.tv", "example.com",
        ])
        #expect(links.first?.label == .officialWebsite)
        #expect(links.last?.label == .website)
    }

    @Test func `the recorded Hades detail maps every website`() throws {
        let detail = GameDetail(dto: try Fixtures.decode(.gameDetail, as: GameDTO.self))
        let links = GameWebsiteLink.links(for: detail.websites)
        #expect(links.count == 16)
        #expect(links.first?.label == .officialWebsite)
        #expect(!links.contains { $0.label == .website }, "Every Hades website type is known")
    }
}

struct GameDescriptionExcerptTests {
    @Test func `short summaries show whole`() {
        #expect(GameDescriptionSection.excerpt("A short summary.") == nil)
    }

    @Test func `long summaries are cut at a word boundary`() throws {
        let summary = String(repeating: "Zagreus fights through the underworld, ", count: 12)
        let excerpt = try #require(GameDescriptionSection.excerpt(summary))
        #expect(excerpt.hasSuffix("…"))
        #expect(excerpt.count <= GameDescriptionSection.excerptLength + 1)
        #expect(summary.hasPrefix(String(excerpt.dropLast())))
        #expect(!excerpt.dropLast().hasSuffix(" "))
    }
}
