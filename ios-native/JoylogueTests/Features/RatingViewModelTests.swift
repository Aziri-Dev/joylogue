import Foundation
import Testing
@testable import Joylogue

@MainActor
struct RatingViewModelTests {
    private let hades = PreviewFixtures.hades

    private func makeViewModel(_ library: SwiftDataLibraryRepository, gameID: Int? = nil) -> RatingViewModelImpl {
        RatingViewModelImpl(library: library, toasts: ToastCenter(), gameID: gameID ?? hades.id)
    }

    @Test func `loads the saved rating as the selection`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .completed, sourceURL: nil)
        try await library.updateRating(gameID: hades.id, to: Rating(3.5))
        let viewModel = makeViewModel(library)
        #expect(viewModel.state == .loading)
        await viewModel.load()
        #expect(viewModel.state.value == RatingScreen(game: hades, savedRating: Rating(3.5)))
        #expect(viewModel.selection == Rating(3.5))
        #expect(!viewModel.canSave, "Nothing changed yet")
        #expect(viewModel.canRemove)
    }

    @Test func `a game that isn't in the backlog is empty`() async throws {
        let viewModel = makeViewModel(try makeLibrary(), gameID: 999)
        await viewModel.load()
        #expect(viewModel.state == .empty)
        #expect(!viewModel.canSave)
    }

    @Test func `saving writes the selection`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .completed, sourceURL: nil)
        let viewModel = makeViewModel(library)
        await viewModel.load()
        #expect(!viewModel.canRemove)
        viewModel.selection = Rating(4.5)
        #expect(viewModel.canSave)
        #expect(await viewModel.save())
        #expect(try await library.entry(gameID: hades.id)?.rating == Rating(4.5))
        #expect(viewModel.state.value?.savedRating == Rating(4.5))
        #expect(viewModel.haptic?.kind == .success)
        #expect(!viewModel.canSave)
    }

    @Test func `save without a selection does nothing`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .completed, sourceURL: nil)
        let viewModel = makeViewModel(library)
        await viewModel.load()
        #expect(await viewModel.save() == false)
        #expect(viewModel.haptic == nil)
    }

    @Test func `remove rating clears it`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .completed, sourceURL: nil)
        try await library.updateRating(gameID: hades.id, to: Rating(2))
        let viewModel = makeViewModel(library)
        await viewModel.load()
        #expect(await viewModel.removeRating())
        #expect(try await library.entry(gameID: hades.id)?.rating == nil)
        #expect(viewModel.selection == nil)
        #expect(viewModel.haptic?.kind == .removed)
        #expect(!viewModel.canRemove)
    }

    @Test func `a failed write keeps the sheet open and reports it`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .completed, sourceURL: nil)
        let viewModel = makeViewModel(library)
        await viewModel.load()
        try await library.remove(gameID: hades.id)
        viewModel.selection = Rating(5)
        #expect(await viewModel.save() == false)
        #expect(viewModel.haptic?.kind == .failure)
        #expect(!viewModel.isSaving)
    }
}
