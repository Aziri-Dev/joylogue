import Foundation
import Observation

/// What the rating sheet shows: the game and its saved rating.
struct RatingScreen: Equatable {
    var game: Game
    /// The rating stored in the backlog (`nil` when unrated).
    var savedRating: Rating?
}

/// Reference feature (AGENTS.md §11). The sheet edits a draft `selection`; `save()` writes it and
/// `removeRating()` clears the stored rating. Both report success so the sheet can close.
@MainActor
protocol RatingViewModel: AnyObject, Observable {
    var state: LoadState<RatingScreen> { get }
    /// The rating being picked. Starts at the saved rating.
    var selection: Rating? { get set }
    var isSaving: Bool { get }
    var haptic: HapticEvent? { get }

    func load() async
    /// Writes `selection`. Returns `true` on success.
    func save() async -> Bool
    /// Clears the stored rating. Returns `true` on success.
    func removeRating() async -> Bool
}

extension RatingViewModel {
    /// Save is enabled once a rating is picked that differs from the stored one.
    var canSave: Bool {
        guard let selection, !isSaving, let screen = state.value else { return false }
        return selection != screen.savedRating
    }

    var canRemove: Bool {
        !isSaving && state.value?.savedRating != nil
    }
}

@MainActor
@Observable
final class RatingViewModelImpl: RatingViewModel {
    private(set) var state: LoadState<RatingScreen> = .loading
    var selection: Rating?
    private(set) var isSaving = false
    private(set) var haptic: HapticEvent?

    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let gameID: Int
    @ObservationIgnored private let ratingManager: RatingManager

    init(library: any LibraryRepository, toasts: ToastCenter, gameID: Int, ratingManager: RatingManager = .shared) {
        self.library = library
        self.toasts = toasts
        self.gameID = gameID
        self.ratingManager = ratingManager
    }

    func load() async {
        do {
            guard let entry = try await library.entry(gameID: gameID) else {
                state = .empty
                return
            }
            state = .loaded(RatingScreen(game: entry.game, savedRating: entry.rating))
            selection = entry.rating
        } catch {
            state = .failed(UserFacingError(error))
        }
    }

    func save() async -> Bool {
        guard canSave, let selection else { return false }
        return await write(selection, failure: "Unable to save rating")
    }

    func removeRating() async -> Bool {
        guard canRemove else { return false }
        return await write(nil, failure: "Unable to remove rating")
    }

    private func write(_ rating: Rating?, failure: LocalizedStringResource) async -> Bool {
        isSaving = true
        defer { isSaving = false }
        do {
            let entry = try await library.updateRating(gameID: gameID, to: rating)
            state = .loaded(RatingScreen(game: entry.game, savedRating: entry.rating))
            selection = entry.rating
            haptic = HapticEvent(rating == nil ? .removed : .success)
            // A completed game that was just rated is a happy moment for the review prompt.
            if rating != nil, entry.status == .completed { ratingManager.gameCompletedAndRated() }
            return true
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show(failure, style: .failure)
            return false
        }
    }
}

@MainActor
@Observable
final class RatingViewModelPreview: RatingViewModel {
    var state: LoadState<RatingScreen>
    var selection: Rating?
    var isSaving = false
    var haptic: HapticEvent?

    init(state: LoadState<RatingScreen>) {
        self.state = state
        selection = state.value?.savedRating
    }

    static func rated(_ value: Double) -> RatingViewModelPreview {
        RatingViewModelPreview(state: .loaded(RatingScreen(game: PreviewFixtures.hades, savedRating: Rating(value))))
    }

    static var unrated: RatingViewModelPreview {
        RatingViewModelPreview(state: .loaded(RatingScreen(game: PreviewFixtures.hades, savedRating: nil)))
    }

    func load() async {}
    func save() async -> Bool { true }
    func removeRating() async -> Bool { true }
}
