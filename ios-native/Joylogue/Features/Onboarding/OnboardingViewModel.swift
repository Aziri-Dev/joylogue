import Foundation
import Observation

/// The onboarding steps (`app/(onboarding)/*` without notifications and the paywall).
enum OnboardingStep: Int, CaseIterable, Comparable {
    /// Cover wall and "Build my backlog".
    case welcome
    /// "Where do you play?"
    case platforms
    /// "Add your first game": popular starting points or a search.
    case firstGame
    /// "Played it already?": an optional rating, then the game is saved.
    case rating

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    /// 1-based position in the progress bar (the welcome screen has none).
    var progressIndex: Int { rawValue }
    static let progressCount = 3
}

/// Full onboarding (plan §1.3 #25): Skip on every step; once finished or skipped it never comes
/// back (§7). Platforms are saved when the platforms step continues, so skipping later keeps them.
@MainActor
protocol OnboardingViewModel: AnyObject, Observable {
    var step: OnboardingStep { get }
    var selectedPlatforms: Set<PlatformPreference> { get }
    var canContinue: Bool { get }
    /// Popular starting points shown before a search.
    var startingPoints: [Game] { get }
    /// `nil` while the query is shorter than two characters.
    var results: LoadState<[Game]>? { get }
    var selectedGame: Game? { get }
    var rating: Rating? { get set }
    var isSaving: Bool { get }
    var haptic: HapticEvent? { get }

    func start()
    func toggle(_ platform: PlatformPreference)
    /// Saves the platforms and moves to the first-game step.
    func continueFromPlatforms()
    /// Called from `.task(id: query)`: minimum length, 300 ms debounce, then a search.
    func queryChanged(_ query: String) async
    func select(_ game: Game)
    func back()
    /// Saves the picked game (Want to play, or Completed with the rating) and finishes
    /// onboarding. Returns `true` on success.
    func finish() async -> Bool
    /// Ends onboarding for good, keeping anything already saved.
    func skip()
}

@MainActor
@Observable
final class OnboardingViewModelImpl: OnboardingViewModel {
    static let minimumQueryLength = 2
    static let pageSize = 12
    /// Expo's curated starting points (Hades with its correct id, see `PreviewFixtures`).
    static let startingPointIDs = [119133, 119171, 250616, 113112, 72, 7342]

    private(set) var step: OnboardingStep = .welcome
    private(set) var selectedPlatforms: Set<PlatformPreference>
    private(set) var results: LoadState<[Game]>?
    private(set) var selectedGame: Game?
    var rating: Rating?
    private(set) var isSaving = false
    private(set) var haptic: HapticEvent?
    let startingPoints: [Game]

    @ObservationIgnored private let preferences: any PreferencesRepository
    @ObservationIgnored private let catalog: any GameCatalogRepository
    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let debounce: Duration

    init(
        preferences: any PreferencesRepository,
        catalog: any GameCatalogRepository,
        library: any LibraryRepository,
        toasts: ToastCenter,
        debounce: Duration = .milliseconds(300)
    ) {
        self.preferences = preferences
        self.catalog = catalog
        self.library = library
        self.toasts = toasts
        self.debounce = debounce
        selectedPlatforms = Set(preferences.selectedPlatforms)
        let demo = PreviewFixtures.demoBacklog().map(\.game)
        startingPoints = Self.startingPointIDs.compactMap { id in demo.first { $0.id == id } }
    }

    var canContinue: Bool { !selectedPlatforms.isEmpty }

    func start() {
        step = .platforms
    }

    func toggle(_ platform: PlatformPreference) {
        if selectedPlatforms.contains(platform) {
            selectedPlatforms.remove(platform)
        } else {
            selectedPlatforms.insert(platform)
        }
    }

    func continueFromPlatforms() {
        guard canContinue else { return }
        preferences.selectedPlatforms = Array(selectedPlatforms)
        step = .firstGame
    }

    func queryChanged(_ query: String) async {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.count >= Self.minimumQueryLength else {
            results = nil
            return
        }
        results = .loading
        do {
            try await Task.sleep(for: debounce)
            let games = try await catalog.search(query: normalized, limit: Self.pageSize, offset: 0)
            let ranked = PlatformPreference.rank(games, by: preferences.selectedPlatforms)
            results = ranked.isEmpty ? .empty : .loaded(ranked)
        } catch is CancellationError {
            return
        } catch {
            results = .failed(UserFacingError(error))
        }
    }

    func select(_ game: Game) {
        selectedGame = game
        rating = nil
        step = .rating
    }

    func back() {
        switch step {
        case .welcome: break
        case .platforms: step = .welcome
        case .firstGame: step = .platforms
        case .rating: step = .firstGame
        }
    }

    func finish() async -> Bool {
        guard !isSaving, let game = selectedGame else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            if let rating {
                try await library.save(game, status: .completed, sourceURL: nil)
                try await library.updateRating(gameID: game.id, to: rating)
            } else {
                try await library.save(game, status: .wantToPlay, sourceURL: nil)
            }
            preferences.onboardingStatus = .completed
            haptic = HapticEvent(.success)
            return true
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to add game", style: .failure)
            return false
        }
    }

    func skip() {
        preferences.onboardingStatus = .skipped
    }
}

@MainActor
@Observable
final class OnboardingViewModelPreview: OnboardingViewModel {
    var step: OnboardingStep
    var selectedPlatforms: Set<PlatformPreference>
    var results: LoadState<[Game]>?
    var selectedGame: Game?
    var rating: Rating?
    var isSaving = false
    var haptic: HapticEvent?
    let startingPoints: [Game] = PreviewFixtures.demoBacklog().prefix(6).map(\.game)

    init(
        step: OnboardingStep = .welcome,
        selectedPlatforms: Set<PlatformPreference> = [],
        results: LoadState<[Game]>? = nil,
        selectedGame: Game? = nil
    ) {
        self.step = step
        self.selectedPlatforms = selectedPlatforms
        self.results = results
        self.selectedGame = selectedGame
    }

    var canContinue: Bool { !selectedPlatforms.isEmpty }

    func start() { step = .platforms }
    func toggle(_ platform: PlatformPreference) {
        if selectedPlatforms.contains(platform) { selectedPlatforms.remove(platform) } else { selectedPlatforms.insert(platform) }
    }
    func continueFromPlatforms() { step = .firstGame }
    func queryChanged(_ query: String) async {}
    func select(_ game: Game) {
        selectedGame = game
        step = .rating
    }
    func back() {
        if let previous = OnboardingStep(rawValue: step.rawValue - 1) { step = previous }
    }
    func finish() async -> Bool { true }
    func skip() {}
}
