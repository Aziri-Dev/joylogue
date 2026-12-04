import Foundation
import Observation

/// Games of one genre or platform (`app/genre/[id].tsx`, `app/platform/[id].tsx`): the proxy's
/// popularity order, 12 per page, loaded as the list scrolls.
@MainActor
protocol BrowseResultsViewModel: AnyObject, Observable {
    var target: BrowseTarget { get }
    var state: LoadState<[Game]> { get }
    var hasNextPage: Bool { get }
    var isLoadingNextPage: Bool { get }
    var nextPageError: UserFacingError? { get }
    func load() async
    func loadNextPage() async
}

@MainActor
@Observable
final class BrowseResultsViewModelImpl: BrowseResultsViewModel {
    static let pageSize = 12

    let target: BrowseTarget
    private(set) var state: LoadState<[Game]> = .loading
    private(set) var hasNextPage = false
    private(set) var isLoadingNextPage = false
    private(set) var nextPageError: UserFacingError?

    @ObservationIgnored private let catalog: any GameCatalogRepository

    init(target: BrowseTarget, catalog: any GameCatalogRepository) {
        self.target = target
        self.catalog = catalog
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            let page = try await fetch(offset: 0)
            hasNextPage = page.count == Self.pageSize
            state = page.isEmpty ? .empty : .loaded(page)
        } catch is CancellationError {
            return
        } catch {
            state = .failed(UserFacingError(error))
        }
    }

    func loadNextPage() async {
        guard hasNextPage, !isLoadingNextPage, let games = state.value else { return }
        isLoadingNextPage = true
        nextPageError = nil
        defer { isLoadingNextPage = false }
        do {
            let page = try await fetch(offset: games.count)
            hasNextPage = page.count == Self.pageSize
            var seen = Set(games.map(\.id))
            state = .loaded(games + page.filter { seen.insert($0.id).inserted })
        } catch is CancellationError {
            return
        } catch {
            nextPageError = UserFacingError(error)
        }
    }

    private func fetch(offset: Int) async throws -> [Game] {
        switch target {
        case .genre(let genre):
            try await catalog.browseGenre(id: genre.id, query: nil, limit: Self.pageSize, offset: offset)
        case .platform(let platform):
            try await catalog.browsePlatform(slug: platform.slug, query: nil, limit: Self.pageSize, offset: offset)
        }
    }
}

@MainActor
@Observable
final class BrowseResultsViewModelPreview: BrowseResultsViewModel {
    let target: BrowseTarget
    var state: LoadState<[Game]>
    var hasNextPage = false
    var isLoadingNextPage = false
    var nextPageError: UserFacingError?

    init(target: BrowseTarget = .genre(BrowseCatalog.genres[8]), state: LoadState<[Game]>) {
        self.target = target
        self.state = state
    }

    static var filled: BrowseResultsViewModelPreview {
        BrowseResultsViewModelPreview(state: .loaded(PreviewFixtures.searchResults))
    }

    func load() async {}
    func loadNextPage() async {}
}
