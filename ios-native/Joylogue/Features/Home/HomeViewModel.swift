import Foundation
import Observation

/// Tonight's Pick as the hero shows it.
struct TonightsPick: Equatable {
    var entry: BacklogEntry
    /// How many want-to-play games the pick rotates through (Shuffle needs two).
    var candidateCount: Int
    /// Main story length, once `/playtimes` answered.
    var mainStory: Duration?

    var game: Game { entry.game }
    var canShuffle: Bool { candidateCount > 1 }
    var approximateHours: Int? { TonightsPickEngine.approximateHours(mainStory) }
}

/// The parts of Home that come from the local library.
struct HomeLibrary: Equatable {
    /// `nil` when nothing is on the want-to-play list (the hero shows "Build your queue").
    var pick: TonightsPick?
    /// `nil` once the checklist is done or dismissed.
    var gettingStarted: GettingStartedProgress?
    var forgottenSaves: [ForgottenSave]
}

/// "Because you liked {seed}": one similar game you don't track yet.
struct HomeRecommendation: Equatable {
    var seed: Game
    var recommendation: GameRecommendation
    var isTracked: Bool
}

/// Home (`app/(tabs)/(home)/index.tsx`): Tonight's Pick, Getting Started and the rails.
/// Rails are `.loading` (skeleton), `.loaded` (content), or `.empty` / `.failed` (hidden).
@MainActor
protocol HomeViewModel: AnyObject, Observable {
    var library: LoadState<HomeLibrary> { get }
    var upcoming: LoadState<[Game]> { get }
    var recommendation: LoadState<HomeRecommendation> { get }
    var quickWins: LoadState<[QuickWin]> { get }
    var isStarting: Bool { get }
    var isAddingRecommendation: Bool { get }
    var haptic: HapticEvent? { get }

    func load() async
    /// Refreshes the library parts after every write. Runs until cancelled.
    func observeLibrary() async
    /// Moves the pick to Playing, announces it and moves on to the next candidate.
    func startPlaying() async
    /// The next candidate, wrapping around.
    func shuffle()
    func dismissGettingStarted()
    func addRecommendation() async
}

@MainActor
@Observable
final class HomeViewModelImpl: HomeViewModel {
    static let upcomingLimit = 12
    static let upcomingDays = 365
    static let recommendationLimit = 12

    private(set) var library: LoadState<HomeLibrary> = .loading
    private(set) var upcoming: LoadState<[Game]> = .loading
    private(set) var recommendation: LoadState<HomeRecommendation> = .loading
    private(set) var quickWins: LoadState<[QuickWin]> = .loading
    private(set) var isStarting = false
    private(set) var isAddingRecommendation = false
    private(set) var haptic: HapticEvent?

    @ObservationIgnored private var candidates: [BacklogEntry] = []
    @ObservationIgnored private var playtimes: [Int: GameDetail.Playtime] = [:]

    @ObservationIgnored private let libraryRepository: any LibraryRepository
    @ObservationIgnored private let catalog: any GameCatalogRepository
    @ObservationIgnored private let preferences: any PreferencesRepository
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let now: () -> Date

    init(
        library: any LibraryRepository,
        catalog: any GameCatalogRepository,
        preferences: any PreferencesRepository,
        toasts: ToastCenter,
        now: @escaping () -> Date = { .now }
    ) {
        self.libraryRepository = library
        self.catalog = catalog
        self.preferences = preferences
        self.toasts = toasts
        self.now = now
    }

    func load() async {
        async let upcomingLoad: Void = loadUpcoming()
        await reloadLibrary()
        await upcomingLoad
    }

    func observeLibrary() async {
        for await _ in libraryRepository.changes() {
            await reloadLibrary()
        }
    }

    func startPlaying() async {
        guard !isStarting, let pick = library.value?.pick else { return }
        isStarting = true
        defer { isStarting = false }
        do {
            try await libraryRepository.updateStatus(gameID: pick.entry.gameID, to: .playing)
            preferences.tonightPickGameID = TonightsPickEngine.next(afterStarting: pick.entry.gameID, in: candidates)
            haptic = HapticEvent(.startPlaying)
            toasts.show("Now playing \(pick.game.name)")
            await reloadLibrary()
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to start game", style: .failure)
        }
    }

    func shuffle() {
        guard var screen = library.value, let pick = screen.pick,
              let nextID = TonightsPickEngine.shuffle(from: pick.entry.gameID, in: candidates),
              let next = candidates.first(where: { $0.gameID == nextID })
        else { return }
        preferences.tonightPickGameID = nextID
        screen.pick = TonightsPick(entry: next, candidateCount: candidates.count, mainStory: playtimes[nextID]?.mainStory)
        library = .loaded(screen)
        haptic = HapticEvent(.shuffle)
        if playtimes[nextID] == nil {
            Task { await loadPickPlaytime(nextID) }
        }
    }

    func dismissGettingStarted() {
        var progress = preferences.gettingStarted
        progress.isDismissed = true
        preferences.gettingStarted = progress
        guard var screen = library.value else { return }
        screen.gettingStarted = nil
        library = .loaded(screen)
    }

    func addRecommendation() async {
        guard !isAddingRecommendation, var current = recommendation.value, !current.isTracked else { return }
        isAddingRecommendation = true
        defer { isAddingRecommendation = false }
        do {
            try await libraryRepository.save(current.recommendation.game, status: .wantToPlay, sourceURL: nil)
            current.isTracked = true
            recommendation = .loaded(current)
            haptic = HapticEvent(.success)
            toasts.show("Added to backlog")
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to add game", style: .failure)
        }
    }

    // MARK: - Private

    private func reloadLibrary() async {
        let entries: [BacklogEntry]
        do {
            entries = try await libraryRepository.entries()
        } catch {
            library = .failed(UserFacingError(error))
            quickWins = .empty
            recommendation = .empty
            return
        }
        let platforms = preferences.selectedPlatforms
        candidates = TonightsPickEngine.candidates(from: entries, preferences: platforms)
        let pickID = TonightsPickEngine.resolve(storedID: preferences.tonightPickGameID, in: candidates)
        if pickID != preferences.tonightPickGameID { preferences.tonightPickGameID = pickID }
        let pick = candidates.first { $0.gameID == pickID }.map {
            TonightsPick(entry: $0, candidateCount: candidates.count, mainStory: playtimes[$0.gameID]?.mainStory)
        }
        library = .loaded(HomeLibrary(
            pick: pick,
            gettingStarted: updateGettingStarted(entries),
            forgottenSaves: ForgottenSavesEngine.saves(from: entries, now: now())
        ))

        async let wins: Void = loadQuickWins(entries: entries, platforms: platforms, pickID: pickID)
        async let similar: Void = loadRecommendation(entries: entries, platforms: platforms)
        _ = await (wins, similar)
    }

    /// Steps stay checked once done; both done hides the card for good.
    private func updateGettingStarted(_ entries: [BacklogEntry]) -> GettingStartedProgress? {
        var progress = preferences.gettingStarted
        if !entries.isEmpty { progress.hasSavedGame = true }
        if entries.contains(where: { $0.status == .playing || $0.status == .completed || $0.startedAt != nil }) {
            progress.hasPickedGame = true
        }
        if progress.isComplete { progress.isDismissed = true }
        if progress != preferences.gettingStarted { preferences.gettingStarted = progress }
        return progress.isDismissed ? nil : progress
    }

    private func loadUpcoming() async {
        do {
            let games = try await catalog.upcoming(limit: Self.upcomingLimit, days: Self.upcomingDays)
            let ranked = PlatformPreference.rank(games, by: preferences.selectedPlatforms)
            upcoming = ranked.isEmpty ? .empty : .loaded(ranked)
        } catch is CancellationError {
            return
        } catch {
            upcoming = .failed(UserFacingError(error))
        }
    }

    private func loadQuickWins(entries: [BacklogEntry], platforms: [PlatformPreference], pickID: Int?) async {
        let quickCandidates = QuickWinsEngine.candidates(from: entries, preferences: platforms)
        guard !quickCandidates.isEmpty else {
            quickWins = .empty
            return
        }
        if quickWins.value == nil { quickWins = .loading }
        do {
            let ids = quickCandidates.map(\.gameID)
            playtimes.merge(try await catalog.playtimes(ids: ids)) { _, new in new }
            if let pickID, !ids.contains(pickID) { await loadPickPlaytime(pickID) }
            let wins = QuickWinsEngine.quickWins(candidates: quickCandidates, playtimes: playtimes)
            quickWins = wins.isEmpty ? .empty : .loaded(wins)
            applyPickPlaytime()
        } catch is CancellationError {
            return
        } catch {
            quickWins = .failed(UserFacingError(error))
        }
    }

    private func loadPickPlaytime(_ gameID: Int) async {
        guard let answer = try? await catalog.playtimes(ids: [gameID]) else { return }
        playtimes.merge(answer) { _, new in new }
        applyPickPlaytime()
    }

    private func applyPickPlaytime() {
        guard var screen = library.value, var pick = screen.pick else { return }
        let mainStory = playtimes[pick.entry.gameID]?.mainStory
        guard pick.mainStory != mainStory else { return }
        pick.mainStory = mainStory
        screen.pick = pick
        library = .loaded(screen)
    }

    /// Seed: the highest-rated completed game, most recently completed first on ties.
    private func loadRecommendation(entries: [BacklogEntry], platforms: [PlatformPreference]) async {
        let seed = entries
            .filter { $0.status == .completed }
            .sorted {
                let left = $0.rating?.value ?? 0, right = $1.rating?.value ?? 0
                if left != right { return left > right }
                return ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
            }
            .first
        guard let seed else {
            recommendation = .empty
            return
        }
        let tracked = Set(entries.map(\.gameID))
        // Keep showing a game that was just added from this card ("In backlog").
        if let current = recommendation.value, current.seed.id == seed.gameID, tracked.contains(current.recommendation.id) {
            recommendation = .loaded(HomeRecommendation(seed: seed.game, recommendation: current.recommendation, isTracked: true))
            return
        }
        if recommendation.value == nil { recommendation = .loading }
        do {
            let similar = try await catalog.recommendations(id: seed.gameID, limit: Self.recommendationLimit)
            let ranked = PlatformPreference.rank(similar, by: platforms) { $0.game.platforms }
            if let match = ranked.first(where: { !tracked.contains($0.id) }) {
                recommendation = .loaded(HomeRecommendation(seed: seed.game, recommendation: match, isTracked: false))
            } else {
                recommendation = .empty
            }
        } catch is CancellationError {
            return
        } catch {
            recommendation = .failed(UserFacingError(error))
        }
    }
}

@MainActor
@Observable
final class HomeViewModelPreview: HomeViewModel {
    var library: LoadState<HomeLibrary>
    var upcoming: LoadState<[Game]>
    var recommendation: LoadState<HomeRecommendation>
    var quickWins: LoadState<[QuickWin]>
    var isStarting = false
    var isAddingRecommendation = false
    var haptic: HapticEvent?

    init(
        library: LoadState<HomeLibrary>,
        upcoming: LoadState<[Game]> = .empty,
        recommendation: LoadState<HomeRecommendation> = .empty,
        quickWins: LoadState<[QuickWin]> = .empty
    ) {
        self.library = library
        self.upcoming = upcoming
        self.recommendation = recommendation
        self.quickWins = quickWins
    }

    /// The demo backlog: a pick, every rail filled.
    static var demo: HomeViewModelPreview {
        let backlog = PreviewFixtures.demoBacklog()
        let candidates = TonightsPickEngine.candidates(from: backlog, preferences: [])
        let library = HomeLibrary(
            pick: candidates.first.map { TonightsPick(entry: $0, candidateCount: candidates.count, mainStory: .seconds(43_200)) },
            gettingStarted: nil,
            forgottenSaves: ForgottenSavesEngine.saves(from: backlog, now: .now)
        )
        let upcoming = PreviewFixtures.searchResults.map { game in
            var game = game
            game.releaseDate = .now.addingTimeInterval(86_400 * 30)
            return game
        }
        return HomeViewModelPreview(
            library: .loaded(library),
            upcoming: .loaded(upcoming),
            recommendation: .loaded(HomeRecommendation(
                seed: PreviewFixtures.hades,
                recommendation: GameRecommendation(game: PreviewFixtures.entry(228525).game, artworkURL: nil),
                isTracked: false
            )),
            quickWins: .loaded(candidates.enumerated().map { QuickWin(game: $1.game, mainStoryHours: Double($0) * 2.5 + 4) })
        )
    }

    /// A fresh install: nothing saved, the checklist showing, rails still loading.
    static var empty: HomeViewModelPreview {
        HomeViewModelPreview(
            library: .loaded(HomeLibrary(pick: nil, gettingStarted: GettingStartedProgress(), forgottenSaves: [])),
            upcoming: .loading
        )
    }

    func load() async {}
    func observeLibrary() async {}
    func startPlaying() async {}
    func shuffle() {}
    func dismissGettingStarted() {
        guard var screen = library.value else { return }
        screen.gettingStarted = nil
        library = .loaded(screen)
    }
    func addRecommendation() async {}
}
