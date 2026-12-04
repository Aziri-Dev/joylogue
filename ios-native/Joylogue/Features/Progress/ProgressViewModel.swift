import Foundation
import Observation

struct ProgressScreen: Equatable {
    var game: Game
    var status: BacklogStatus
    /// Saved progress in percent, 0…100.
    var progress: Int
}

/// The follow-up questions after progress reaches 100 % (`app/progress.tsx`).
enum ProgressPrompt: Equatable, Identifiable {
    /// "Mark as completed?"
    case markCompleted
    /// "Game completed. Would you like to rate it?"
    case rate

    var id: Self { self }
}

@MainActor
protocol ProgressViewModel: AnyObject, Observable {
    var state: LoadState<ProgressScreen> { get }
    var isSaving: Bool { get }
    var prompt: ProgressPrompt? { get set }
    var haptic: HapticEvent? { get }

    func load() async
    /// Saves `value` (clamped to 0…100). Crossing from below 100 to 100 on a game that isn't
    /// completed yet asks "Mark as completed?".
    func commit(_ value: Int) async
    /// Marks the game completed, then asks "Rate it?".
    func markCompleted() async
}

@MainActor
@Observable
final class ProgressViewModelImpl: ProgressViewModel {
    private(set) var state: LoadState<ProgressScreen> = .loading
    private(set) var isSaving = false
    var prompt: ProgressPrompt?
    private(set) var haptic: HapticEvent?

    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let gameID: Int

    init(library: any LibraryRepository, toasts: ToastCenter, gameID: Int) {
        self.library = library
        self.toasts = toasts
        self.gameID = gameID
    }

    func load() async {
        do {
            guard let entry = try await library.entry(gameID: gameID) else {
                state = .empty
                return
            }
            state = .loaded(Self.screen(entry))
        } catch {
            state = .failed(UserFacingError(error))
        }
    }

    func commit(_ value: Int) async {
        guard !isSaving, let screen = state.value else { return }
        let next = StatusTransition.progress(value, total: 100)
        guard next != screen.progress else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let entry = try await library.updateProgress(gameID: gameID, current: next)
            state = .loaded(Self.screen(entry))
            haptic = HapticEvent(.success)
            if screen.progress < 100, next == 100, entry.status != .completed {
                prompt = .markCompleted
            }
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to save progress", style: .failure)
        }
    }

    func markCompleted() async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let entry = try await library.updateStatus(gameID: gameID, to: .completed)
            state = .loaded(Self.screen(entry))
            haptic = HapticEvent(.success)
            prompt = .rate
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to complete game", style: .failure)
        }
    }

    private static func screen(_ entry: BacklogEntry) -> ProgressScreen {
        ProgressScreen(game: entry.game, status: entry.status, progress: entry.progressPercent)
    }
}

@MainActor
@Observable
final class ProgressViewModelPreview: ProgressViewModel {
    var state: LoadState<ProgressScreen>
    var isSaving = false
    var prompt: ProgressPrompt?
    var haptic: HapticEvent?

    init(state: LoadState<ProgressScreen>) {
        self.state = state
    }

    static func playing(_ progress: Int) -> ProgressViewModelPreview {
        ProgressViewModelPreview(state: .loaded(ProgressScreen(
            game: PreviewFixtures.hades,
            status: progress >= 100 ? .completed : .playing,
            progress: progress
        )))
    }

    func load() async {}
    func commit(_ value: Int) async {
        guard var screen = state.value else { return }
        screen.progress = value
        state = .loaded(screen)
    }
    func markCompleted() async {}
}
