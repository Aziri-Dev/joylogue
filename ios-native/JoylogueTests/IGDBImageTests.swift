import Foundation
import Testing
@testable import Joylogue

struct IGDBImageTests {
    private let cover = URL(string: "https://images.igdb.com/igdb/image/upload/t_cover_big/co39vc.jpg")!

    @Test(arguments: [
        (IGDBImage.Size.coverBig2x, "https://images.igdb.com/igdb/image/upload/t_cover_big_2x/co39vc.jpg"),
        (.thumb, "https://images.igdb.com/igdb/image/upload/t_thumb/co39vc.jpg"),
        (.screenshotBig, "https://images.igdb.com/igdb/image/upload/t_screenshot_big/co39vc.jpg"),
        (.hd720, "https://images.igdb.com/igdb/image/upload/t_720p/co39vc.jpg"),
    ])
    func `rewrites the size segment`(size: IGDBImage.Size, expected: String) {
        #expect(IGDBImage.url(cover, size: size)?.absoluteString == expected)
    }

    @Test func `protocol-relative strings become https`() {
        let url = IGDBImage.url("//images.igdb.com/igdb/image/upload/t_thumb/abc.jpg", size: .coverBig2x)
        #expect(url?.absoluteString == "https://images.igdb.com/igdb/image/upload/t_cover_big_2x/abc.jpg")
    }

    @Test func `leaves non-IGDB URLs alone`() {
        let other = URL(string: "https://example.com/t_thumb/a.jpg")!
        #expect(IGDBImage.url(other, size: .coverBig2x) == other)
    }

    @Test func `leaves URLs without a size segment alone`() {
        let plain = URL(string: "https://images.igdb.com/igdb/image/upload/abc.jpg")!
        #expect(IGDBImage.url(plain, size: .coverBig2x) == plain)
    }

    @Test func `nil and empty input give nil`() {
        #expect(IGDBImage.url(nil as URL?, size: .coverBig) == nil)
        #expect(IGDBImage.url("", size: .coverBig) == nil)
    }

    @Test func `works on every fixture cover`() throws {
        let games = try Fixtures.decode(.search, as: GamesResponseDTO.self).games
        for game in games {
            guard let cover = game.coverUrl else { continue }
            let rewritten = try #require(IGDBImage.url(cover, size: .coverBig2x))
            #expect(rewritten.absoluteString.contains("/t_cover_big_2x/"))
            #expect(rewritten.lastPathComponent == cover.lastPathComponent)
        }
    }
}
