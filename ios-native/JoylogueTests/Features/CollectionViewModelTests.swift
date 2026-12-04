import Foundation
import Testing
@testable import Joylogue

struct CollectionFiltersTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func entry(_ id: Int, _ name: String, rating: Double? = nil, source: String? = nil, daysAgo: Double) -> BacklogEntry {
        BacklogEntry(
            game: Game(id: id, name: name),
            status: .completed,
            rating: rating.map(Rating.init),
            sourceURL: source.flatMap(URL.init(string:)),
            addedAt: now.addingTimeInterval(-daysAgo * 86_400)
        )
    }

    private var entries: [BacklogEntry] {
        [
            entry(1, "Zelda", rating: 4, source: "https://youtu.be/x", daysAgo: 3),
            entry(2, "Ábzû", daysAgo: 1),
            entry(3, "Hades", rating: 5, source: "https://www.tiktok.com/@a", daysAgo: 2),
            entry(4, "Inside", rating: 4, daysAgo: 5),
        ]
    }

    @Test func `recent is newest first`() {
        #expect(CollectionFilters().apply(to: entries, query: "").map(\.gameID) == [2, 3, 1, 4])
    }

    @Test func `highest rated puts unrated last and keeps recent order for ties`() {
        #expect(CollectionFilters(sort: .rating).apply(to: entries, query: "").map(\.gameID) == [3, 1, 4, 2])
    }

    @Test func `title uses localized order`() {
        #expect(CollectionFilters(sort: .title).apply(to: entries, query: "").map(\.gameID) == [2, 3, 4, 1])
    }

    @Test func `rating and source filters`() {
        #expect(CollectionFilters(rating: .notRated).apply(to: entries, query: "").map(\.gameID) == [2])
        #expect(CollectionFilters(rating: .rated).apply(to: entries, query: "").count == 3)
        #expect(CollectionFilters(source: .tiktok).apply(to: entries, query: "").map(\.gameID) == [3])
        #expect(CollectionFilters(source: .manual).apply(to: entries, query: "").map(\.gameID) == [2, 4])
        #expect(CollectionFilters(source: .tiktok).isFiltering)
        #expect(!CollectionFilters(sort: .title).isFiltering)
    }

    @Test func `search ignores case and diacritics`() {
        #expect(CollectionFilters().apply(to: entries, query: " abzu ").map(\.gameID) == [2])
        #expect(CollectionFilters().apply(to: entries, query: "HAD").map(\.gameID) == [3])
    }
}

@MainActor
struct StatusCollectionViewModelTests {
    @Test func `shows only its status and empties after removal`() async throws {
        let library = try makeLibrary(PreviewFixtures.demoBacklog())
        let viewModel = StatusCollectionViewModelImpl(status: .shelved, library: library, toasts: ToastCenter())
        await viewModel.load()
        let content = try #require(viewModel.state.value)
        #expect(content.visible.map(\.game.name) == ["Hades II"])
        await viewModel.remove(gameID: 228525)
        #expect(viewModel.state == .empty)
        #expect(viewModel.haptic?.kind == .removed)
    }

    @Test func `changing the status moves the game out of the collection`() async throws {
        let library = try makeLibrary(PreviewFixtures.demoBacklog())
        let viewModel = StatusCollectionViewModelImpl(status: .abandoned, library: library, toasts: ToastCenter())
        await viewModel.load()
        await viewModel.setStatus(.playing, gameID: 1942)
        #expect(viewModel.state == .empty)
        #expect(try await library.entry(gameID: 1942)?.status == .playing)
    }

    @Test func `all games shows every entry and its title`() async throws {
        let viewModel = StatusCollectionViewModelImpl(status: nil, library: try makeLibrary(PreviewFixtures.demoBacklog()), toasts: ToastCenter())
        await viewModel.load()
        #expect(viewModel.state.value?.total == 12)
        #expect(String(localized: viewModel.title) == String(localized: "All games"))
    }
}

@MainActor
struct BacklogViewModelTests {
    @Test func `groups the demo backlog`() async throws {
        let viewModel = BacklogViewModelImpl(library: try makeLibrary(PreviewFixtures.demoBacklog()))
        await viewModel.load()
        let screen = try #require(viewModel.state.value)
        #expect(screen.playing.map(\.gameID) == [1877, 119133, 119171])
        #expect(screen.all.count == 12)
        #expect(screen.statuses.map(\.status) == [.wantToPlay, .completed, .shelved, .abandoned])
        #expect(screen.statuses.map(\.count) == [3, 4, 1, 1])
        #expect(screen.statuses.first?.latest?.name == "Helldivers 2")
    }

    @Test func `an empty library is empty`() async throws {
        let viewModel = BacklogViewModelImpl(library: try makeLibrary())
        await viewModel.load()
        #expect(viewModel.state == .empty)
    }
}

@MainActor
struct OnboardingViewModelTests {
    @Test func `continue saves platforms and completes`() {
        let preferences = InMemoryPreferencesRepository(onboardingStatus: .notStarted)
        let viewModel = OnboardingViewModelImpl(preferences: preferences)
        #expect(!viewModel.canContinue)
        viewModel.toggle(.pc)
        viewModel.toggle(.xbox)
        viewModel.toggle(.xbox)
        viewModel.finish()
        #expect(preferences.selectedPlatforms == [.pc])
        #expect(preferences.onboardingStatus == .completed)
    }

    @Test func `skip finishes onboarding without platforms`() {
        let preferences = InMemoryPreferencesRepository(onboardingStatus: .notStarted, selectedPlatforms: [.mobile])
        OnboardingViewModelImpl(preferences: preferences).skip()
        #expect(preferences.onboardingStatus == .skipped)
        #expect(preferences.selectedPlatforms.isEmpty)
    }
}
