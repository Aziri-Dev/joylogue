import Foundation
import Testing
@testable import Joylogue

@MainActor
struct HomeViewModelTests {
    private let now = Date.now
    /// Demo want-to-play games, newest first: Helldivers 2, Red Dead Redemption 2, It Takes Two.
    private let helldivers = 250616, redDead = 25076, itTakesTwo = 135243

    private func playtime(hours: Double) -> GameDetail.Playtime {
        GameDetail.Playtime(mainStory: .seconds(Int64(hours * 3_600)), mainPlusExtras: nil, completionist: nil, submissions: 4)
    }

    private func makeViewModel(
        library: SwiftDataLibraryRepository,
        catalog: FakeCatalog = FakeCatalog(),
        preferences: InMemoryPreferencesRepository = InMemoryPreferencesRepository(),
        toasts: ToastCenter = ToastCenter()
    ) -> HomeViewModelImpl {
        HomeViewModelImpl(library: library, catalog: catalog, preferences: preferences, toasts: toasts, now: { now })
    }

    @Test func `picks the newest want-to-play game and remembers it`() async throws {
        let preferences = InMemoryPreferencesRepository()
        let viewModel = makeViewModel(library: try makeLibrary(PreviewFixtures.demoBacklog(now: now)), preferences: preferences)
        #expect(viewModel.library == .loading)
        await viewModel.load()
        let pick = try #require(viewModel.library.value?.pick)
        #expect(pick.entry.gameID == helldivers)
        #expect(pick.candidateCount == 3)
        #expect(preferences.tonightPickGameID == helldivers)
    }

    @Test func `a stored pick survives a relaunch`() async throws {
        let preferences = InMemoryPreferencesRepository(tonightPickGameID: itTakesTwo)
        let viewModel = makeViewModel(library: try makeLibrary(PreviewFixtures.demoBacklog(now: now)), preferences: preferences)
        await viewModel.load()
        #expect(viewModel.library.value?.pick?.entry.gameID == itTakesTwo)
    }

    @Test func `preferred platforms rank the candidates`() async throws {
        // Red Dead Redemption 2 is the only Xbox game on the list.
        let preferences = InMemoryPreferencesRepository(selectedPlatforms: [.xbox])
        let viewModel = makeViewModel(library: try makeLibrary(PreviewFixtures.demoBacklog(now: now)), preferences: preferences)
        await viewModel.load()
        #expect(viewModel.library.value?.pick?.entry.gameID == redDead)
    }

    @Test func `shuffle wraps around and is persisted`() async throws {
        let preferences = InMemoryPreferencesRepository()
        let viewModel = makeViewModel(library: try makeLibrary(PreviewFixtures.demoBacklog(now: now)), preferences: preferences)
        await viewModel.load()
        var picks: [Int?] = []
        for _ in 0..<3 {
            viewModel.shuffle()
            picks.append(viewModel.library.value?.pick?.entry.gameID)
        }
        #expect(picks == [redDead, itTakesTwo, helldivers])
        #expect(preferences.tonightPickGameID == helldivers)
        #expect(viewModel.haptic?.kind == .shuffle)
    }

    @Test func `start playing moves the pick to Playing, announces it and moves on`() async throws {
        let library = try makeLibrary(PreviewFixtures.demoBacklog(now: now))
        let preferences = InMemoryPreferencesRepository(tonightPickGameID: redDead)
        let toasts = ToastCenter()
        let viewModel = makeViewModel(library: library, preferences: preferences, toasts: toasts)
        await viewModel.load()
        await viewModel.startPlaying()
        #expect(try await library.entry(gameID: redDead)?.status == .playing)
        #expect(viewModel.library.value?.pick?.entry.gameID == helldivers, "The first candidate left")
        #expect(viewModel.library.value?.pick?.candidateCount == 2)
        #expect(preferences.tonightPickGameID == helldivers)
        #expect(viewModel.haptic?.kind == .startPlaying)
        #expect(toasts.current?.style == .success)
        #expect(!viewModel.isStarting)
    }

    @Test func `the last candidate leaves an empty pick`() async throws {
        let library = try makeLibrary([BacklogEntry(game: PreviewFixtures.hades, status: .wantToPlay, addedAt: now)])
        let viewModel = makeViewModel(library: library)
        await viewModel.load()
        #expect(viewModel.library.value?.pick?.canShuffle == false)
        await viewModel.startPlaying()
        #expect(viewModel.library.value?.pick == nil)
    }

    @Test func `an empty library shows the checklist and no pick`() async throws {
        let preferences = InMemoryPreferencesRepository()
        let viewModel = makeViewModel(library: try makeLibrary(), preferences: preferences)
        await viewModel.load()
        let library = try #require(viewModel.library.value)
        #expect(library.pick == nil)
        #expect(library.gettingStarted == GettingStartedProgress())
        #expect(library.forgottenSaves.isEmpty)
        #expect(viewModel.quickWins == .empty)
        #expect(viewModel.recommendation == .empty)
        viewModel.dismissGettingStarted()
        #expect(viewModel.library.value?.gettingStarted == nil)
        #expect(preferences.gettingStarted.isDismissed)
    }

    @Test func `getting started checks steps off and hides itself when both are done`() async throws {
        let library = try makeLibrary()
        let preferences = InMemoryPreferencesRepository()
        let viewModel = makeViewModel(library: library, preferences: preferences)
        await viewModel.load()
        try await library.save(PreviewFixtures.hades, status: .wantToPlay, sourceURL: nil)
        await viewModel.load()
        #expect(viewModel.library.value?.gettingStarted == GettingStartedProgress(hasSavedGame: true))
        try await library.updateStatus(gameID: PreviewFixtures.hades.id, to: .playing)
        await viewModel.load()
        #expect(viewModel.library.value?.gettingStarted == nil)
        #expect(preferences.gettingStarted.isDismissed)
        // Removing the game later doesn't bring the checklist back.
        try await library.remove(gameID: PreviewFixtures.hades.id)
        await viewModel.load()
        #expect(viewModel.library.value?.gettingStarted == nil)
    }

    @Test func `still on your wishlist shows saves older than two weeks`() async throws {
        let viewModel = makeViewModel(library: try makeLibrary(PreviewFixtures.demoBacklog(now: now)))
        await viewModel.load()
        #expect(Set(viewModel.library.value?.forgottenSaves.map(\.id) ?? []) == [redDead, itTakesTwo])
    }

    @Test func `coming soon is ranked by platform and hidden when empty or failed`() async throws {
        let games = [
            Game(id: 1, name: "PC game", platforms: ["PC (Microsoft Windows)"]),
            Game(id: 2, name: "Switch game", platforms: ["Nintendo Switch"]),
        ]
        let loaded = makeViewModel(
            library: try makeLibrary(),
            catalog: FakeCatalog(upcoming: games),
            preferences: InMemoryPreferencesRepository(selectedPlatforms: [.nintendo])
        )
        await loaded.load()
        #expect(loaded.upcoming.value?.map(\.id) == [2, 1])

        let empty = makeViewModel(library: try makeLibrary(), catalog: FakeCatalog())
        await empty.load()
        #expect(empty.upcoming == .empty)

        let failing = FakeCatalog(upcoming: games)
        failing.fail(with: .offline)
        let failed = makeViewModel(library: try makeLibrary(), catalog: failing)
        await failed.load()
        #expect(failed.upcoming == .failed(.offline))
    }

    @Test func `quick wins use the playtimes and give the pick its length`() async throws {
        let catalog = FakeCatalog(playtimes: [
            helldivers: playtime(hours: 30),
            redDead: playtime(hours: 4.4),
            itTakesTwo: playtime(hours: 11.9),
        ])
        let viewModel = makeViewModel(library: try makeLibrary(PreviewFixtures.demoBacklog(now: now)), catalog: catalog)
        await viewModel.load()
        #expect(viewModel.quickWins.value?.map(\.game.id) == [redDead, itTakesTwo])
        #expect(viewModel.quickWins.value?.map(\.mainStoryHours) == [4.5, 12])
        #expect(viewModel.library.value?.pick?.approximateHours == 30)
        #expect(catalog.requestedPlaytimeIDs.first == [helldivers, redDead, itTakesTwo])
    }

    @Test func `because you liked seeds from the best completed game and skips tracked games`() async throws {
        let hadesII = PreviewFixtures.entry(228525, now: now).game
        let ravenswatch = Game(id: 208417, name: "Ravenswatch", platforms: ["PC (Microsoft Windows)"])
        let catalog = FakeCatalog(recommendations: [
            GameRecommendation(game: hadesII, artworkURL: nil),
            GameRecommendation(game: ravenswatch, artworkURL: nil),
        ])
        let library = try makeLibrary(PreviewFixtures.demoBacklog(now: now))
        let viewModel = makeViewModel(library: library, catalog: catalog)
        await viewModel.load()
        let content = try #require(viewModel.recommendation.value)
        // Hades, Portal 2 and Zelda are all rated 5; Hades was completed most recently.
        #expect(content.seed.id == 113112)
        #expect(content.recommendation.id == ravenswatch.id, "Hades II is already in the backlog")
        #expect(!content.isTracked)

        await viewModel.addRecommendation()
        #expect(viewModel.recommendation.value?.isTracked == true)
        #expect(try await library.entry(gameID: ravenswatch.id)?.status == .wantToPlay)
        // After the library reloads, the card still shows the game it just added.
        await viewModel.load()
        #expect(viewModel.recommendation.value?.recommendation.id == ravenswatch.id)
        #expect(viewModel.recommendation.value?.isTracked == true)
    }

    @Test func `observes library writes`() async throws {
        let library = try makeLibrary()
        let viewModel = makeViewModel(library: library)
        await viewModel.load()
        let observation = Task { await viewModel.observeLibrary() }
        defer { observation.cancel() }
        try await Task.sleep(for: .milliseconds(50))
        try await library.save(PreviewFixtures.hades, status: .wantToPlay, sourceURL: nil)
        let updated = await waitFor { viewModel.library.value?.pick?.entry.gameID == PreviewFixtures.hades.id }
        #expect(updated)
    }
}

/// Polls `condition` on the main actor for up to two seconds.
@MainActor
func waitFor(_ condition: () -> Bool) async -> Bool {
    for _ in 0..<40 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(50))
    }
    return condition()
}
