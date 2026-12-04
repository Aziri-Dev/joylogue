import Foundation
import Testing
@testable import Joylogue

@MainActor
struct GameDetailViewModelTests {
    private let hades = PreviewFixtures.hades

    private func makeViewModel(catalog: FakeCatalog, library: SwiftDataLibraryRepository) -> GameDetailViewModelImpl {
        GameDetailViewModelImpl(gameID: hades.id, preview: hades, catalog: catalog, library: library, toasts: ToastCenter())
    }

    @Test func `loads the detail of an unsaved game`() async throws {
        let viewModel = makeViewModel(catalog: FakeCatalog(detail: PreviewFixtures.hadesDetail), library: try makeLibrary())
        #expect(viewModel.state == .loading)
        await viewModel.load()
        #expect(viewModel.state.value?.detail.game.name == "Hades")
        #expect(viewModel.state.value?.entry == nil)
    }

    @Test func `loads the backlog entry alongside the detail`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .playing, sourceURL: nil)
        let viewModel = makeViewModel(catalog: FakeCatalog(detail: PreviewFixtures.hadesDetail), library: library)
        await viewModel.load()
        #expect(viewModel.state.value?.entry?.status == .playing)
        #expect(viewModel.state.value?.isOfflineFallback == false)
    }

    @Test func `offline falls back to the saved game`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .playing, sourceURL: nil)
        let catalog = FakeCatalog(detail: PreviewFixtures.hadesDetail)
        catalog.fail(with: .offline)
        let viewModel = makeViewModel(catalog: catalog, library: library)
        await viewModel.load()
        #expect(viewModel.state.value?.isOfflineFallback == true)
        #expect(viewModel.state.value?.entry?.status == .playing)
    }

    @Test func `offline without a saved game fails`() async throws {
        let catalog = FakeCatalog(detail: PreviewFixtures.hadesDetail)
        catalog.fail(with: .offline)
        let viewModel = makeViewModel(catalog: catalog, library: try makeLibrary())
        await viewModel.load()
        #expect(viewModel.state == .failed(.offline))
    }

    @Test func `save adds the game as want to play`() async throws {
        let library = try makeLibrary()
        let viewModel = makeViewModel(catalog: FakeCatalog(detail: PreviewFixtures.hadesDetail), library: library)
        await viewModel.load()
        await viewModel.save()
        #expect(viewModel.state.value?.entry?.status == .wantToPlay)
        #expect(viewModel.haptic?.kind == .success)
        #expect(try await library.entries().count == 1)
    }

    @Test func `status changes apply the transition and pick the haptic`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .wantToPlay, sourceURL: nil)
        let viewModel = makeViewModel(catalog: FakeCatalog(detail: PreviewFixtures.hadesDetail), library: library)
        await viewModel.load()

        await viewModel.setStatus(.playing)
        #expect(viewModel.state.value?.entry?.startedAt != nil)
        #expect(viewModel.haptic?.kind == .startPlaying)

        let previous = viewModel.haptic
        await viewModel.setStatus(.playing)
        #expect(viewModel.haptic == previous, "Unchanged status gives no feedback")

        await viewModel.setStatus(.completed)
        #expect(viewModel.state.value?.entry?.progressCurrent == 100)
        #expect(viewModel.haptic?.kind == .selection)
    }

    @Test func `remove deletes the game`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .completed, sourceURL: nil)
        let viewModel = makeViewModel(catalog: FakeCatalog(detail: PreviewFixtures.hadesDetail), library: library)
        await viewModel.load()
        #expect(await viewModel.remove())
        #expect(viewModel.haptic?.kind == .removed)
        #expect(try await library.entries().isEmpty)
    }

    @Test func `writes from the sheets refresh the entry`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .playing, sourceURL: nil)
        let viewModel = makeViewModel(catalog: FakeCatalog(detail: PreviewFixtures.hadesDetail), library: library)
        await viewModel.load()
        let observer = Task { await viewModel.observeLibrary() }
        defer { observer.cancel() }
        try await Task.sleep(for: .milliseconds(20))
        try await library.updateProgress(gameID: hades.id, current: 51)
        try await library.updateRating(gameID: hades.id, to: Rating(4.5))
        for _ in 0..<50 where viewModel.state.value?.entry?.rating == nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(viewModel.state.value?.entry?.progressCurrent == 51)
        #expect(viewModel.state.value?.entry?.rating == Rating(4.5))
    }
}
