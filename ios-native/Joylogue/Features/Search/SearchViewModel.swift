import Foundation
import Observation

/// What the Search screen shows below the field.
enum SearchPhase: Equatable {
    /// Fewer than two characters: a prompt.
    case idle
    case results(LoadState<SearchResults>)
}

struct SearchResults: Equatable {
    /// After filters and sort.
    var games: [Game]
    /// How many results were loaded before filtering (to tell "no results" from "filtered out").
    var unfilteredCount: Int
}

@MainActor
protocol SearchViewModel: AnyObject, Observable {
    var phase: SearchPhase { get }
    var filters: SearchFilters { get set }
    var hasNextPage: Bool { get }
    var isLoadingNextPage: Bool { get }
    var nextPageError: UserFacingError? { get }
    /// Increments after every successful quick add (drives `.sensoryFeedback(.success)`).
    var addedCount: Int { get }

    func status(for gameID: Int) -> BacklogStatus?
    func isAdding(_ gameID: Int) -> Bool
    /// Called from `.task(id: query)`: trims, enforces the minimum length, debounces, searches.
    func queryChanged(_ query: String) async
    func retry() async
    func loadNextPage() async
    /// Saves `game` as Want to play with `sourceURL` (kept from link import). Returns `true` once saved.
    @discardableResult
    func quickAdd(_ game: Game, sourceURL: URL?) async -> Bool
    /// Keeps the tracked-status badges in sync with the library. Runs until cancelled.
    func observeLibrary() async
}

extension SearchViewModel {
    func quickAdd(_ game: Game) async {
        await quickAdd(game, sourceURL: nil)
    }
}

@MainActor
@Observable
final class SearchViewModelImpl: SearchViewModel {
    static let minimumQueryLength = 2
    static let pageSize = 12

    private(set) var hasNextPage = false
    private(set) var isLoadingNextPage = false
    private(set) var nextPageError: UserFacingError?
    private(set) var addedCount = 0
    var filters = SearchFilters()

    /// `nil` while idle.
    private var resultsState: LoadState<[Game]>?
    private var pages: [[Game]] = []
    private var tracked: [Int: BacklogStatus] = [:]
    private var adding: Set<Int> = []
    private var query = ""
    private var loadedQuery: String?

    @ObservationIgnored private let catalog: any GameCatalogRepository
    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let preferences: any PreferencesRepository
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private let now: () -> Date

    init(
        catalog: any GameCatalogRepository,
        library: any LibraryRepository,
        preferences: any PreferencesRepository,
        toasts: ToastCenter,
        debounce: Duration = .milliseconds(300),
        now: @escaping () -> Date = { .now }
    ) {
        self.catalog = catalog
        self.library = library
        self.preferences = preferences
        self.toasts = toasts
        self.debounce = debounce
        self.now = now
    }

    var phase: SearchPhase {
        guard let resultsState else { return .idle }
        switch resultsState {
        case .loading: return .results(.loading)
        case .empty: return .results(.empty)
        case .failed(let error): return .results(.failed(error))
        case .loaded(let games):
            let visible = filters.apply(to: games, trackedIDs: Set(tracked.keys), now: now())
            return .results(.loaded(SearchResults(games: visible, unfilteredCount: games.count)))
        }
    }

    func status(for gameID: Int) -> BacklogStatus? { tracked[gameID] }
    func isAdding(_ gameID: Int) -> Bool { adding.contains(gameID) }

    func queryChanged(_ rawQuery: String) async {
        let normalized = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized == loadedQuery, resultsState?.value != nil || resultsState == .empty { return }
        query = normalized
        loadedQuery = nil
        pages = []
        hasNextPage = false
        nextPageError = nil
        guard normalized.count >= Self.minimumQueryLength else {
            resultsState = nil
            return
        }
        resultsState = .loading
        do {
            try await Task.sleep(for: debounce)
        } catch {
            return
        }
        await loadFirstPage()
    }

    func retry() async {
        guard query.count >= Self.minimumQueryLength else { return }
        resultsState = .loading
        await loadFirstPage()
    }

    func loadNextPage() async {
        guard hasNextPage, !isLoadingNextPage, case .loaded = resultsState else { return }
        let requested = query
        isLoadingNextPage = true
        nextPageError = nil
        defer { isLoadingNextPage = false }
        do {
            let page = try await catalog.search(query: requested, limit: Self.pageSize, offset: pages.count * Self.pageSize)
            guard requested == query else { return }
            append(page)
        } catch is CancellationError {
            return
        } catch {
            nextPageError = UserFacingError(error)
        }
    }

    @discardableResult
    func quickAdd(_ game: Game, sourceURL: URL?) async -> Bool {
        guard tracked[game.id] == nil, !adding.contains(game.id) else { return false }
        tracked[game.id] = .wantToPlay
        adding.insert(game.id)
        defer { adding.remove(game.id) }
        do {
            try await library.save(game, status: .wantToPlay, sourceURL: sourceURL)
            addedCount += 1
            toasts.show("Added to backlog")
            return true
        } catch {
            tracked.removeValue(forKey: game.id)
            toasts.show("Unable to add game", style: .failure)
            return false
        }
    }

    func observeLibrary() async {
        await refreshTracked()
        for await _ in library.changes() {
            await refreshTracked()
        }
    }

    // MARK: - Private

    private func loadFirstPage() async {
        let requested = query
        do {
            let page = try await catalog.search(query: requested, limit: Self.pageSize, offset: 0)
            guard requested == query, !Task.isCancelled else { return }
            pages = []
            append(page)
            loadedQuery = requested
        } catch is CancellationError {
            return
        } catch {
            guard requested == query else { return }
            resultsState = .failed(UserFacingError(error))
        }
    }

    /// Ranks the page on its own (so earlier rows never move), appends it and de-duplicates by id.
    private func append(_ page: [Game]) {
        pages.append(PlatformPreference.rank(page, by: preferences.selectedPlatforms))
        hasNextPage = page.count == Self.pageSize
        var seen = Set<Int>()
        let games = pages.joined().filter { seen.insert($0.id).inserted }
        resultsState = games.isEmpty ? .empty : .loaded(games)
    }

    private func refreshTracked() async {
        guard let entries = try? await library.entries() else { return }
        var map = Dictionary(uniqueKeysWithValues: entries.map { ($0.gameID, $0.status) })
        // Keep optimistic adds that are still being written.
        for id in adding where map[id] == nil { map[id] = .wantToPlay }
        tracked = map
    }
}

@MainActor
@Observable
final class SearchViewModelPreview: SearchViewModel {
    var phase: SearchPhase
    var filters = SearchFilters()
    var hasNextPage = false
    var isLoadingNextPage = false
    var nextPageError: UserFacingError?
    var addedCount = 0
    private var tracked: [Int: BacklogStatus]

    init(phase: SearchPhase, tracked: [Int: BacklogStatus] = [:]) {
        self.phase = phase
        self.tracked = tracked
    }

    static var filled: SearchViewModelPreview {
        let games = PreviewFixtures.searchResults
        return SearchViewModelPreview(
            phase: .results(.loaded(SearchResults(games: games, unfilteredCount: games.count))),
            tracked: [119133: .playing, 72: .completed]
        )
    }

    func status(for gameID: Int) -> BacklogStatus? { tracked[gameID] }
    func isAdding(_ gameID: Int) -> Bool { false }
    func queryChanged(_ query: String) async {}
    func retry() async {}
    func loadNextPage() async {}
    func quickAdd(_ game: Game, sourceURL: URL?) async -> Bool { tracked[game.id] = .wantToPlay; return true }
    func observeLibrary() async {}
}
