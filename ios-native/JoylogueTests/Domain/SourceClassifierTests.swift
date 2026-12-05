import Foundation
import Testing
@testable import Joylogue

struct SourceClassifierTests {
    @Test(arguments: [
        ("https://www.youtube.com/watch?v=1", GameSourceKind.youtube),
        ("https://m.youtube.com/watch?v=1", .youtube),
        ("https://youtu.be/abc", .youtube),
        ("http://youtube.com.", .youtube),
        ("https://www.tiktok.com/@a/video/1", .tiktok),
        ("https://vm.tiktok.com/x", .tiktok),
        ("https://www.instagram.com/reel/x", .instagram),
        ("https://notyoutube.com/watch", .otherLink),
        ("https://youtube.com.evil.example/x", .otherLink),
        ("https://instagram.example.com/x", .otherLink),
        ("https://example.com/games/it-takes-two", .otherLink),
        ("ftp://youtube.com/x", .otherLink),
        ("https://user:pw@youtube.com/x", .otherLink),
    ])
    func `classifies by exact domain`(url: String, kind: GameSourceKind) throws {
        let link = try #require(URL(string: url) as URL?)
        #expect(SourceClassifier.kind(for: link) == kind)
    }

    @Test func `no link means manual`() {
        #expect(SourceClassifier.kind(for: nil) == .manual)
        #expect(SourceClassifier.source(for: nil) == nil)
    }

    @Test func `source names the platform or the host without www`() throws {
        let youtube = try #require(SourceClassifier.source(for: URL(string: "https://www.youtube.com/watch?v=1")))
        #expect(youtube.name == "YouTube")
        #expect(youtube.kind == .youtube)
        let other = try #require(SourceClassifier.source(for: URL(string: "https://www.example.com/a")))
        #expect(other.name == "example.com")
        #expect(other.kind == .otherLink)
    }

    @Test func `invalid links have no source row`() {
        #expect(SourceClassifier.source(for: URL(string: "mailto:a@b.c")) == nil)
        #expect(SourceClassifier.source(for: URL(string: "https://user@youtube.com")) == nil)
    }

    @Test func `filter ids match Expo`() {
        #expect(GameSourceKind.allCases.map(\.rawValue) == ["tiktok", "youtube", "instagram", "other-link", "manual"])
    }
}
