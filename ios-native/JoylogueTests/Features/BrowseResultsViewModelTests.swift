import Foundation
import Testing
@testable import Joylogue

@MainActor
struct BrowseResultsViewModelTests {
    @Test func `loads pages of twelve and de-duplicates`() async throws {
        let games = FakeCatalog.games(1, count: 20) + FakeCatalog.games(5, count: 2)
        let viewModel = BrowseResultsViewModelImpl(target: .genre(BrowseCatalog.genres[0]), catalog: FakeCatalog(browse: games))
        await viewModel.load()
        #expect(viewModel.state.value?.count == 12)
        #expect(viewModel.hasNextPage)
        await viewModel.loadNextPage()
        #expect(viewModel.state.value?.map(\.id) == Array(1...20), "Repeated ids are dropped")
        #expect(!viewModel.hasNextPage)
    }

    @Test func `empty and failed`() async throws {
        let empty = BrowseResultsViewModelImpl(target: .platform(BrowseCatalog.featured[0]), catalog: FakeCatalog())
        await empty.load()
        #expect(empty.state == .empty)
        let catalog = FakeCatalog(browse: FakeCatalog.games(1, count: 3))
        catalog.fail(with: .rateLimited)
        let failed = BrowseResultsViewModelImpl(target: .platform(BrowseCatalog.featured[0]), catalog: catalog)
        await failed.load()
        #expect(failed.state == .failed(.rateLimited))
    }
}
