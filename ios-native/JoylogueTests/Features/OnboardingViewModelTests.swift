import Foundation
import Testing
@testable import Joylogue

@MainActor
struct OnboardingViewModelTests {
    private func makeViewModel(
        preferences: InMemoryPreferencesRepository = InMemoryPreferencesRepository(onboardingStatus: .notStarted),
        catalog: FakeCatalog = FakeCatalog(),
        library: SwiftDataLibraryRepository
    ) -> OnboardingViewModelImpl {
        OnboardingViewModelImpl(preferences: preferences, catalog: catalog, library: library, toasts: ToastCenter(), debounce: .zero)
    }

    @Test func `walks welcome, platforms, first game and rating, and back`() throws {
        let viewModel = makeViewModel(library: try makeLibrary())
        #expect(viewModel.step == .welcome)
        viewModel.start()
        #expect(viewModel.step == .platforms)
        #expect(!viewModel.canContinue)
        viewModel.continueFromPlatforms()
        #expect(viewModel.step == .platforms, "Continue needs a platform")
        viewModel.toggle(.pc)
        viewModel.continueFromPlatforms()
        #expect(viewModel.step == .firstGame)
        viewModel.select(PreviewFixtures.hades)
        #expect(viewModel.step == .rating)
        #expect(viewModel.selectedGame == PreviewFixtures.hades)
        viewModel.back()
        #expect(viewModel.step == .firstGame)
        viewModel.back()
        viewModel.back()
        #expect(viewModel.step == .welcome)
    }

    @Test func `continuing saves the platforms in canonical order`() throws {
        let preferences = InMemoryPreferencesRepository(onboardingStatus: .notStarted)
        let viewModel = makeViewModel(preferences: preferences, library: try makeLibrary())
        viewModel.start()
        viewModel.toggle(.pc)
        viewModel.toggle(.playstation)
        viewModel.toggle(.xbox)
        viewModel.toggle(.xbox)
        viewModel.continueFromPlatforms()
        #expect(Set(preferences.selectedPlatforms) == [.playstation, .pc])
        #expect(preferences.onboardingStatus == .notStarted, "Not finished yet")
    }

    @Test func `skipping on any step finishes for good and keeps saved platforms`() throws {
        let preferences = InMemoryPreferencesRepository(onboardingStatus: .notStarted)
        let viewModel = makeViewModel(preferences: preferences, library: try makeLibrary())
        viewModel.start()
        viewModel.toggle(.nintendo)
        viewModel.continueFromPlatforms()
        viewModel.skip()
        #expect(preferences.onboardingStatus == .skipped)
        #expect(preferences.onboardingStatus.isFinished)
        #expect(preferences.selectedPlatforms == [.nintendo])
    }

    @Test func `search needs two characters and ranks by the chosen platforms`() async throws {
        let games = FakeCatalog.games(1, count: 4) // odd ids PC, even ids Xbox
        let catalog = FakeCatalog(pages: [0: games])
        let preferences = InMemoryPreferencesRepository(onboardingStatus: .notStarted, selectedPlatforms: [.xbox])
        let viewModel = makeViewModel(preferences: preferences, catalog: catalog, library: try makeLibrary())
        await viewModel.queryChanged(" h ")
        #expect(viewModel.results == nil)
        #expect(catalog.searchedQueries.isEmpty)
        await viewModel.queryChanged("halo")
        #expect(viewModel.results?.value?.map(\.id) == [2, 4, 1, 3])
        await viewModel.queryChanged("")
        #expect(viewModel.results == nil)
    }

    @Test func `search reports empty results and failures`() async throws {
        let catalog = FakeCatalog()
        let viewModel = makeViewModel(catalog: catalog, library: try makeLibrary())
        await viewModel.queryChanged("zzzz")
        #expect(viewModel.results == .empty)
        catalog.fail(with: .offline)
        await viewModel.queryChanged("zzzzz")
        #expect(viewModel.results == .failed(.offline))
    }

    @Test func `starting points are the six curated games`() throws {
        let viewModel = makeViewModel(library: try makeLibrary())
        #expect(viewModel.startingPoints.map(\.id) == OnboardingViewModelImpl.startingPointIDs)
        #expect(viewModel.startingPoints.allSatisfy { $0.coverURL != nil })
    }

    @Test func `finishing without a rating saves Want to play`() async throws {
        let library = try makeLibrary()
        let preferences = InMemoryPreferencesRepository(onboardingStatus: .notStarted)
        let viewModel = makeViewModel(preferences: preferences, library: library)
        viewModel.select(PreviewFixtures.hades)
        #expect(await viewModel.finish())
        let entry = try #require(try await library.entry(gameID: PreviewFixtures.hades.id))
        #expect(entry.status == .wantToPlay)
        #expect(entry.rating == nil)
        #expect(preferences.onboardingStatus == .completed)
    }

    @Test func `finishing with a rating saves Completed with the rating`() async throws {
        let library = try makeLibrary()
        let preferences = InMemoryPreferencesRepository(onboardingStatus: .notStarted)
        let viewModel = makeViewModel(preferences: preferences, library: library)
        viewModel.select(PreviewFixtures.hades)
        viewModel.rating = Rating(4.5)
        #expect(await viewModel.finish())
        let entry = try #require(try await library.entry(gameID: PreviewFixtures.hades.id))
        #expect(entry.status == .completed)
        #expect(entry.rating == Rating(4.5))
        #expect(entry.completedAt != nil)
        #expect(viewModel.haptic?.kind == .success)
    }

    @Test func `finish without a game does nothing`() async throws {
        let preferences = InMemoryPreferencesRepository(onboardingStatus: .notStarted)
        let viewModel = makeViewModel(preferences: preferences, library: try makeLibrary())
        #expect(await viewModel.finish() == false)
        #expect(preferences.onboardingStatus == .notStarted)
    }
}
