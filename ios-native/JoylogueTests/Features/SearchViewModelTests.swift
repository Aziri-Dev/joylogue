import Foundation
import Testing
@testable import Joylogue

@MainActor
struct SearchViewModelTests {
    private func makeViewModel(
        catalog: FakeCatalog,
        library: (any LibraryRepository)? = nil,
        platforms: [PlatformPreference] = [],
        debounce: Duration = .milliseconds(20)
    ) throws -> SearchViewModelImpl {
        SearchViewModelImpl(
            catalog: catalog,
            library: try library ?? makeLibrary(),
            preferences: InMemoryPreferencesRepository(selectedPlatforms: platforms),
            toasts: ToastCenter(),
            debounce: debounce
        )
    }

    private func games(_ viewModel: SearchViewModelImpl) -> [Int] {
        guard case .results(.loaded(let results)) = viewModel.phase else { return [] }
        return results.games.map(\.id)
    }

    @Test(arguments: ["", " ", "h", "  h  "])
    func `queries under two characters stay idle without a request`(query: String) async throws {
        let catalog = FakeCatalog(pages: [0: FakeCatalog.games(1, count: 3)])
        let viewModel = try makeViewModel(catalog: catalog)
        await viewModel.queryChanged(query)
        #expect(viewModel.phase == .idle)
        #expect(catalog.searches.isEmpty)
    }

    @Test func `a query is trimmed and searched after the debounce`() async throws {
        let catalog = FakeCatalog(pages: [0: FakeCatalog.games(1, count: 3)])
        let viewModel = try makeViewModel(catalog: catalog)
        await viewModel.queryChanged("  hades ")
        #expect(catalog.searchedQueries == ["hades"])
        #expect(games(viewModel) == [1, 2, 3])
    }

    @Test func `typing quickly only searches the last query`() async throws {
        let catalog = FakeCatalog(pages: [0: FakeCatalog.games(1, count: 3)])
        let viewModel = try makeViewModel(catalog: catalog, debounce: .milliseconds(300))
        // `.task(id: query)` cancels the previous task on every keystroke.
        for partial in ["ha", "had", "hade"] {
            let task = Task { await viewModel.queryChanged(partial) }
            try await Task.sleep(for: .milliseconds(20))
            task.cancel()
            await task.value
            #expect(viewModel.phase == .results(.loading))
        }
        await viewModel.queryChanged("hades")
        #expect(catalog.searchedQueries == ["hades"])
    }

    @Test func `the debounce waits before searching`() async throws {
        let catalog = FakeCatalog(pages: [0: FakeCatalog.games(1, count: 3)])
        let viewModel = try makeViewModel(catalog: catalog, debounce: .milliseconds(300))
        let clock = ContinuousClock()
        let elapsed = await clock.measure { await viewModel.queryChanged("hades") }
        #expect(elapsed >= .milliseconds(300))
    }

    @Test func `the same query is not searched twice`() async throws {
        let catalog = FakeCatalog(pages: [0: FakeCatalog.games(1, count: 3)])
        let viewModel = try makeViewModel(catalog: catalog)
        await viewModel.queryChanged("hades")
        await viewModel.queryChanged("hades ")
        #expect(catalog.searches.count == 1)
    }

    @Test func `pages of 12 load until a short page and are de-duplicated`() async throws {
        let catalog = FakeCatalog(pages: [
            0: FakeCatalog.games(1, count: 12),
            12: FakeCatalog.games(11, count: 12), // 11 and 12 repeat
            24: FakeCatalog.games(30, count: 5),
        ])
        let viewModel = try makeViewModel(catalog: catalog)
        await viewModel.queryChanged("hades")
        #expect(viewModel.hasNextPage)
        await viewModel.loadNextPage()
        #expect(viewModel.hasNextPage)
        await viewModel.loadNextPage()
        #expect(!viewModel.hasNextPage)
        await viewModel.loadNextPage()
        #expect(catalog.searches.map(\.offset) == [0, 12, 24])
        let ids = games(viewModel)
        #expect(ids.count == 12 + 10 + 5)
        #expect(Set(ids).count == ids.count)
    }

    @Test func `each page is ranked by preferred platforms on its own`() async throws {
        let catalog = FakeCatalog(pages: [0: FakeCatalog.games(1, count: 12), 12: FakeCatalog.games(13, count: 4)])
        let viewModel = try makeViewModel(catalog: catalog, platforms: [.xbox])
        await viewModel.queryChanged("hades")
        await viewModel.loadNextPage()
        let ids = games(viewModel)
        // Page 1: even (Xbox) ids first, then odd, in API order. Page 2 appended after page 1.
        #expect(Array(ids.prefix(12)) == [2, 4, 6, 8, 10, 12, 1, 3, 5, 7, 9, 11])
        #expect(Array(ids.suffix(4)) == [14, 16, 13, 15])
    }

    @Test func `errors show a retryable state`() async throws {
        let catalog = FakeCatalog(pages: [0: FakeCatalog.games(1, count: 2)])
        catalog.fail(with: .offline)
        let viewModel = try makeViewModel(catalog: catalog)
        await viewModel.queryChanged("hades")
        #expect(viewModel.phase == .results(.failed(.offline)))
        catalog.fail(with: nil)
        await viewModel.retry()
        #expect(games(viewModel) == [1, 2])
    }

    @Test func `no results is empty, filtered out is loaded with nothing visible`() async throws {
        let catalog = FakeCatalog(pages: [:])
        let viewModel = try makeViewModel(catalog: catalog)
        await viewModel.queryChanged("zzzz")
        #expect(viewModel.phase == .results(.empty))

        let tracked = FakeCatalog(pages: [0: [PreviewFixtures.hades]])
        let library = try makeLibrary()
        try await library.save(PreviewFixtures.hades, status: .playing, sourceURL: nil)
        let filtering = try makeViewModel(catalog: tracked, library: library)
        let observer = Task { await filtering.observeLibrary() }
        defer { observer.cancel() }
        await filtering.queryChanged("hades")
        try await Task.sleep(for: .milliseconds(50))
        filtering.filters.backlog = .notTracked
        #expect(filtering.phase == .results(.loaded(SearchResults(games: [], unfilteredCount: 1))))
    }

    @Test func `quick add saves as want to play and marks the row`() async throws {
        let catalog = FakeCatalog(pages: [0: [PreviewFixtures.hades]])
        let library = try makeLibrary()
        let viewModel = try makeViewModel(catalog: catalog, library: library)
        await viewModel.queryChanged("hades")
        await viewModel.quickAdd(PreviewFixtures.hades)
        #expect(viewModel.status(for: PreviewFixtures.hades.id) == .wantToPlay)
        #expect(viewModel.addedCount == 1)
        #expect(try await library.entry(gameID: PreviewFixtures.hades.id)?.status == .wantToPlay)
        await viewModel.quickAdd(PreviewFixtures.hades)
        #expect(viewModel.addedCount == 1)
    }
}

struct SearchFiltersTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var games: [Game] {
        [
            Game(id: 1, name: "Old", releaseDate: now.addingTimeInterval(-1_000_000)),
            Game(id: 2, name: "TBA"),
            Game(id: 3, name: "Future", releaseDate: now.addingTimeInterval(1_000_000)),
            Game(id: 4, name: "Recent", releaseDate: now.addingTimeInterval(-10)),
        ]
    }

    @Test func `release filter`() {
        #expect(SearchFilters(release: .released).apply(to: games, trackedIDs: [], now: now).map(\.id) == [1, 4])
        #expect(SearchFilters(release: .upcoming).apply(to: games, trackedIDs: [], now: now).map(\.id) == [2, 3])
    }

    @Test func `backlog filter`() {
        #expect(SearchFilters(backlog: .tracked).apply(to: games, trackedIDs: [3], now: now).map(\.id) == [3])
        #expect(SearchFilters(backlog: .notTracked).apply(to: games, trackedIDs: [3], now: now).map(\.id) == [1, 2, 4])
    }

    @Test func `sort puts unknown dates last for newest and first for oldest`() {
        #expect(SearchFilters(sort: .newest).apply(to: games, trackedIDs: [], now: now).map(\.id) == [3, 4, 1, 2])
        #expect(SearchFilters(sort: .oldest).apply(to: games, trackedIDs: [], now: now).map(\.id) == [2, 1, 4, 3])
        #expect(SearchFilters().apply(to: games, trackedIDs: [], now: now).map(\.id) == [1, 2, 3, 4])
        #expect(!SearchFilters().isActive)
        #expect(SearchFilters(sort: .oldest).isActive)
    }
}
