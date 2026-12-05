import Foundation
import Observation

/// Everything the detail screen renders.
struct GameDetailScreen: Equatable {
    var detail: GameDetail
    /// `nil` when the game isn't in the backlog.
    var entry: BacklogEntry?
    /// IGDB couldn't be reached; the screen shows what the backlog knows.
    var isOfflineFallback = false
}

@MainActor
protocol GameDetailViewModel: AnyObject, Observable {
    var gameID: Int { get }
    /// Title and cover shown in the hero while the detail loads.
    var preview: Game? { get }
    var state: LoadState<GameDetailScreen> { get }
    var isSaving: Bool { get }
    var haptic: HapticEvent? { get }
    /// The rendered game card for `ShareLink` (`nil` until rendered).
    var shareCard: ShareCard? { get }

    func load() async
    /// Renders `shareCard` for the current game and entry (the view calls it when `shareKey` changes).
    func prepareShareCard() async
    /// Keeps the entry in sync after the progress/rating sheets write. Runs until cancelled.
    func observeLibrary() async
    func save() async
    func setStatus(_ status: BacklogStatus) async
    /// Returns `true` when the game was removed (the screen then closes).
    func remove() async -> Bool
}

/// What the game card depends on: re-rendered when the status, rating or source changes.
struct GameShareKey: Hashable {
    var gameID: Int
    var entry: BacklogEntry?
}

extension GameDetailViewModel {
    var shareKey: GameShareKey? {
        state.value.map { GameShareKey(gameID: $0.detail.game.id, entry: $0.entry) }
    }
}

@MainActor
@Observable
final class GameDetailViewModelImpl: GameDetailViewModel {
    let gameID: Int
    let preview: Game?
    private(set) var state: LoadState<GameDetailScreen> = .loading
    private(set) var isSaving = false
    private(set) var haptic: HapticEvent?
    private(set) var shareCard: ShareCard?

    @ObservationIgnored private let catalog: any GameCatalogRepository
    @ObservationIgnored private let shareCards: ShareCardRenderer?
    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let toasts: ToastCenter
    /// Where the game was found (link import); saved with it.
    @ObservationIgnored private let sourceURL: URL?

    init(
        gameID: Int,
        preview: Game?,
        sourceURL: URL? = nil,
        catalog: any GameCatalogRepository,
        library: any LibraryRepository,
        toasts: ToastCenter,
        shareCards: ShareCardRenderer? = nil
    ) {
        self.shareCards = shareCards
        self.gameID = gameID
        self.preview = preview
        self.sourceURL = sourceURL
        self.catalog = catalog
        self.library = library
        self.toasts = toasts
    }

    func load() async {
        if state.value == nil { state = .loading }
        let entry = try? await library.entry(gameID: gameID)
        do {
            let detail = try await catalog.detail(id: gameID)
            state = .loaded(GameDetailScreen(detail: detail, entry: entry))
        } catch is CancellationError {
            return
        } catch {
            if let entry {
                // Offline (or IGDB down): the backlog keeps working with what it stored.
                state = .loaded(GameDetailScreen(detail: GameDetail(game: entry.game), entry: entry, isOfflineFallback: true))
            } else {
                state = .failed(UserFacingError(error))
            }
        }
    }

    func prepareShareCard() async {
        guard let shareCards, let screen = state.value else { return }
        let card = await shareCards.gameCard(game: screen.detail.game, entry: screen.entry)
        guard !Task.isCancelled else { return }
        shareCard = card
    }

    func observeLibrary() async {
        for await change in library.changes() {
            switch change {
            case .saved(let id), .updated(let id), .removed(let id):
                guard id == gameID else { continue }
            case .reset:
                break
            }
            await refreshEntry()
        }
    }

    func save() async {
        guard !isSaving, var screen = state.value, screen.entry == nil else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            screen.entry = try await library.save(screen.detail.game, status: .wantToPlay, sourceURL: sourceURL)
            state = .loaded(screen)
            haptic = HapticEvent(.success)
            toasts.show("Added to backlog")
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to add game", style: .failure)
        }
    }

    func setStatus(_ status: BacklogStatus) async {
        guard !isSaving, var screen = state.value, let current = screen.entry, current.status != status else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            screen.entry = try await library.updateStatus(gameID: gameID, to: status)
            state = .loaded(screen)
            haptic = HapticEvent(status == .playing ? .startPlaying : .selection)
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to update status", style: .failure)
        }
    }

    func remove() async -> Bool {
        guard !isSaving, state.value?.entry != nil else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            try await library.remove(gameID: gameID)
            haptic = HapticEvent(.removed)
            toasts.show("Removed from backlog")
            return true
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to remove game", style: .failure)
            return false
        }
    }

    private func refreshEntry() async {
        guard let entry = try? await library.entry(gameID: gameID) else {
            // Removed (or unreadable): show the unsaved state.
            if var screen = state.value { screen.entry = nil; state = .loaded(screen) }
            return
        }
        guard var screen = state.value else { return }
        screen.entry = entry
        state = .loaded(screen)
    }
}

@MainActor
@Observable
final class GameDetailViewModelPreview: GameDetailViewModel {
    let gameID: Int
    let preview: Game?
    var state: LoadState<GameDetailScreen>
    var isSaving = false
    var haptic: HapticEvent?
    var shareCard: ShareCard?

    init(state: LoadState<GameDetailScreen>, preview: Game? = PreviewFixtures.hades) {
        self.gameID = preview?.id ?? 0
        self.preview = preview
        self.state = state
        if let game = state.value?.detail.game {
            shareCard = .preview(title: game.name, link: DeepLink.game(id: game.id).url)
        }
    }

    func prepareShareCard() async {}

    /// Hades in the backlog: playing, 51 %, rated 4.5, saved from YouTube.
    static var saved: GameDetailViewModelPreview {
        var entry = BacklogEntry(
            game: PreviewFixtures.hades,
            status: .playing,
            rating: Rating(4.5),
            sourceURL: URL(string: "https://www.youtube.com/watch?v=YZZFlcE0fWE"),
            progressCurrent: 51,
            addedAt: .now.addingTimeInterval(-86_400 * 20),
            startedAt: .now.addingTimeInterval(-86_400 * 12)
        )
        entry.notes = nil
        return GameDetailViewModelPreview(state: .loaded(GameDetailScreen(detail: PreviewFixtures.hadesDetail, entry: entry)))
    }

    static var notSaved: GameDetailViewModelPreview {
        GameDetailViewModelPreview(state: .loaded(GameDetailScreen(detail: PreviewFixtures.hadesDetail, entry: nil)))
    }

    func load() async {}
    func observeLibrary() async {}
    func save() async {}
    func setStatus(_ status: BacklogStatus) async {
        guard var screen = state.value else { return }
        screen.entry?.status = status
        state = .loaded(screen)
    }
    func remove() async -> Bool { true }
}
