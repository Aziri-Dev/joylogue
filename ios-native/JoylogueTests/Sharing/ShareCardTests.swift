import Foundation
import Testing
import UIKit
@testable import Joylogue

@MainActor
struct ShareCardRendererTests {
    private let renderer = ShareCardRenderer(imagePipeline: .disabled)

    /// `TEST_RUNNER_SHARE_CARD_DUMP=<folder>` writes the rendered cards there for a visual check.
    private func dump(_ card: ShareCard, as name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHARE_CARD_DUMP"] else { return }
        try? card.pngData.write(to: URL(fileURLWithPath: folder).appending(path: "\(name).png"))
    }

    @Test func `renders the game card at 1080 by 1350 with the deep link in its text`() async throws {
        var entry = PreviewFixtures.entry(PreviewFixtures.hades.id)
        entry.rating = Rating(4.5)
        entry.sourceURL = URL(string: "https://www.youtube.com/watch?v=91t0ha9x0AE")
        let card = try #require(await renderer.gameCard(game: PreviewFixtures.hades, entry: entry))
        dump(card, as: "game-card")
        let image = try #require(UIImage(data: card.pngData))
        #expect(image.size.width * image.scale == 1080)
        #expect(image.size.height * image.scale == 1350)
        #expect(card.title == "Hades")
        #expect(card.link.absoluteString == "joylogue-swift://game/113112")
        #expect(card.message.contains("joylogue-swift://game/113112"))
    }

    @Test func `renders a card for a game that isn't saved`() async throws {
        let card = try #require(await renderer.gameCard(game: Game(id: 1942, name: "The Witcher 3: Wild Hunt"), entry: nil))
        #expect(card.link == DeepLink.game(id: 1942).url)
    }

    @Test func `renders list cards and skips empty lists`() async throws {
        let entries = PreviewFixtures.demoBacklog()
        let playing = try #require(await renderer.listCard(.playingNow, entries: entries))
        dump(playing, as: "playing-now")
        let topRated = try #require(await renderer.listCard(.topRated, entries: entries))
        dump(topRated, as: "top-rated")
        #expect(playing.link.absoluteString == "joylogue-swift://backlog/playing")
        #expect(topRated.message.contains("joylogue-swift://backlog/completed"))
        #expect(await renderer.listCard(.playingNow, entries: []) == nil)
    }
}

struct ShareListTests {
    private func entry(_ id: Int, _ status: BacklogStatus, rating: Double? = nil, daysAgo: Double) -> BacklogEntry {
        BacklogEntry(
            game: Game(id: id, name: "Game \(id)"),
            status: status,
            rating: rating.map(Rating.init),
            addedAt: Date(timeIntervalSince1970: 1_800_000_000 - daysAgo * 86_400)
        )
    }

    @Test func `top rated sorts by rating, then newest, and keeps five`() {
        let entries = [
            entry(1, .completed, rating: 4, daysAgo: 1), entry(2, .completed, rating: 5, daysAgo: 9),
            entry(3, .playing, rating: 4, daysAgo: 0), entry(4, .wantToPlay, daysAgo: 0),
            entry(5, .completed, rating: 3, daysAgo: 2), entry(6, .shelved, rating: 2, daysAgo: 3),
            entry(7, .abandoned, rating: 1, daysAgo: 4),
        ]
        #expect(ShareList.topRated.games(from: entries).map(\.gameID) == [2, 3, 1, 5, 6])
    }

    @Test func `status lists keep the backlog order`() {
        let entries = [entry(1, .playing, daysAgo: 0), entry(2, .completed, daysAgo: 1), entry(3, .playing, daysAgo: 2)]
        #expect(ShareList.playingNow.games(from: entries).map(\.gameID) == [1, 3])
        #expect(ShareList(collection: .playing) == .playingNow)
        #expect(ShareList(collection: .completed) == .status(.completed))
        #expect(ShareList.status(.completed).games(from: entries).map(\.gameID) == [2])
    }

    @Test(arguments: [ShareList.playingNow, .topRated, .status(.wantToPlay), .status(.shelved)])
    func `list deep links parse back`(list: ShareList) {
        #expect(DeepLink(url: list.deepLink.url) == list.deepLink)
    }
}

@MainActor
struct ShareViewModelTests {
    @Test func `game detail renders its card and re-renders after a rating`() async throws {
        let library = try makeLibrary()
        try await library.save(PreviewFixtures.hades, status: .completed, sourceURL: nil)
        let viewModel = GameDetailViewModelImpl(
            gameID: PreviewFixtures.hades.id,
            preview: nil,
            catalog: FakeCatalog(detail: PreviewFixtures.hadesDetail),
            library: library,
            toasts: ToastCenter(),
            shareCards: ShareCardRenderer(imagePipeline: .disabled)
        )
        await viewModel.prepareShareCard()
        #expect(viewModel.shareCard == nil, "Nothing to share before loading")
        await viewModel.load()
        let key = viewModel.shareKey
        await viewModel.prepareShareCard()
        let first = try #require(viewModel.shareCard)
        #expect(first.link == DeepLink.game(id: PreviewFixtures.hades.id).url)

        try await library.updateRating(gameID: PreviewFixtures.hades.id, to: Rating(5))
        await viewModel.load()
        #expect(viewModel.shareKey != key, "A new rating changes what the card shows")
        await viewModel.prepareShareCard()
        #expect(viewModel.shareCard?.pngData != first.pngData)
    }

    @Test func `the playing collection shares Playing now and All games shares nothing`() async throws {
        let library = try makeLibrary(PreviewFixtures.demoBacklog())
        let renderer = ShareCardRenderer(imagePipeline: .disabled)
        let playing = StatusCollectionViewModelImpl(status: .playing, library: library, toasts: ToastCenter(), shareCards: renderer)
        await playing.load()
        await playing.prepareShareCard()
        #expect(playing.shareCard?.link.absoluteString == "joylogue-swift://backlog/playing")

        let all = StatusCollectionViewModelImpl(status: nil, library: library, toasts: ToastCenter(), shareCards: renderer)
        await all.load()
        await all.prepareShareCard()
        #expect(all.shareCard == nil)
    }

    @Test func `settings offers the lists that have games`() async throws {
        let library = try makeLibrary()
        let viewModel = SettingsViewModelImpl(
            preferences: InMemoryPreferencesRepository(),
            library: library,
            appearance: AppAppearance(preference: .dark),
            toasts: ToastCenter(),
            shareCards: ShareCardRenderer(imagePipeline: .disabled)
        )
        await viewModel.prepareShareCards()
        #expect(viewModel.shareCards.isEmpty)
        await viewModel.resetDemoData()
        #expect(Set(viewModel.shareCards.keys) == [.playingNow, .topRated], "Reset re-renders with the demo backlog")
    }
}
