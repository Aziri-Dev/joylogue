import Foundation
import SwiftUI
import Testing
@testable import Joylogue

struct DeepLinkTests {
    @Test(arguments: [
        ("joylogue-swift://game/1942", DeepLink.game(id: 1942)),
        ("JOYLOGUE-SWIFT://game/113112", .game(id: 113112)),
        ("joylogue-swift:///game/72", .game(id: 72)),
        ("joylogue-swift://game/1942/", .game(id: 1942)),
        ("joylogue-swift://backlog", .backlog(status: nil)),
        ("joylogue-swift://backlog/playing", .backlog(status: .playing)),
        ("joylogue-swift://backlog/want-to-play", .backlog(status: .wantToPlay)),
        ("joylogue-swift://backlog/wantToPlay", .backlog(status: .wantToPlay)),
        ("joylogue-swift://backlog/COMPLETED", .backlog(status: .completed)),
        ("joylogue-swift://tonight", .tonight),
        ("joylogue-swift://Tonight", .tonight),
    ])
    func `parses valid links`(string: String, expected: DeepLink) throws {
        #expect(DeepLink(url: try #require(URL(string: string))) == expected)
    }

    @Test func `parses an add link with an encoded url`() throws {
        let url = try #require(URL(string: "joylogue-swift://add?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DabC_123%26t%3D5"))
        #expect(DeepLink(url: url) == .add(url: try #require(URL(string: "https://www.youtube.com/watch?v=abC_123&t=5"))))
    }

    @Test func `adds https to a bare host in an add link`() throws {
        let url = try #require(URL(string: "joylogue-swift://add?url=youtu.be%2Fxyz"))
        #expect(DeepLink(url: url) == .add(url: try #require(URL(string: "https://youtu.be/xyz"))))
    }

    @Test(arguments: [
        "joylogue-swift://",
        "joylogue-swift://game",
        "joylogue-swift://game/abc",
        "joylogue-swift://game/0",
        "joylogue-swift://game/-5",
        "joylogue-swift://game/1942/extra",
        "joylogue-swift://game/99999999999999999999999",
        "joylogue-swift://backlog/finished",
        "joylogue-swift://backlog/playing/now",
        "joylogue-swift://add",
        "joylogue-swift://add?url=",
        "joylogue-swift://add?url=ftp%3A%2F%2Fexample.com%2Ffile",
        "joylogue-swift://add?url=javascript%3Aalert(1)",
        "joylogue-swift://add?url=https%3A%2F%2Fuser%3Apass%40example.com",
        "joylogue-swift://add?url=notalink",
        "joylogue-swift://tonight/now",
        "joylogue-swift://settings",
        "joylogue-swift-dev://game/1942",
        "joylogue://game/1942",
        "https://joylogue.app/game/1942",
    ])
    func `ignores invalid links`(string: String) throws {
        #expect(DeepLink(url: try #require(URL(string: string))) == nil)
    }

    @Test(arguments: [
        DeepLink.game(id: 1942), .backlog(status: nil), .backlog(status: .wantToPlay), .backlog(status: .abandoned), .tonight,
        .add(url: URL(string: "https://www.youtube.com/watch?v=abc&t=5")!),
    ])
    func `round-trips through its url`(link: DeepLink) {
        #expect(DeepLink(url: link.url) == link)
    }

    @Test func `the scheme matches Info.plist`() {
        #expect(DeepLink.scheme == AppConfiguration.current.urlScheme)
        #expect(DeepLink.game(id: 1942).url.absoluteString == "joylogue-swift://game/1942")
    }
}

@MainActor
struct AppRouterDeepLinkTests {
    @Test func `a game link pushes the detail on the selected tab and closes the sheet`() {
        let router = AppRouter(selectedTab: .backlog)
        router.present(.rating(gameID: 1))
        router.open(.game(id: 1942))
        #expect(router.selectedTab == .backlog)
        #expect(router.backlogPath == NavigationPath([AppRoute.game(id: 1942, preview: nil)]))
        #expect(router.sheet == nil)
    }

    @Test func `a backlog link shows the status collection on the Backlog tab`() {
        let router = AppRouter()
        router.backlogPath.append(AppRoute.settings)
        router.open(.backlog(status: .playing))
        #expect(router.selectedTab == .backlog)
        #expect(router.backlogPath == NavigationPath([AppRoute.collection(status: .playing)]))
        router.open(.backlog(status: nil))
        #expect(router.backlogPath.isEmpty)
    }

    @Test func `tonight returns Home to its root`() {
        let router = AppRouter(selectedTab: .search)
        router.homePath.append(AppRoute.settings)
        router.open(.tonight)
        #expect(router.selectedTab == .home)
        #expect(router.homePath.isEmpty)
    }
}
