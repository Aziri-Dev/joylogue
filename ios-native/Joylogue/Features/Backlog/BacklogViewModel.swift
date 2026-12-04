import Foundation
import Observation

/// The Backlog tab: Playing Now, the whole library and the four other statuses.
struct BacklogScreen: Equatable {
    struct StatusSummary: Equatable, Identifiable {
        let status: BacklogStatus
        let count: Int
        /// Cover of the most recently added game with this status.
        let latest: Game?
        var id: BacklogStatus { status }
    }

    /// Every `playing` game, most recently added first.
    var playing: [BacklogEntry]
    /// Every game, most recently added first.
    var all: [BacklogEntry]
    /// Want to play, Completed, Shelved, Abandoned (Playing has its own section).
    var statuses: [StatusSummary]

    static let cardStatuses: [BacklogStatus] = [.wantToPlay, .completed, .shelved, .abandoned]

    init(entries: [BacklogEntry]) {
        let sorted = entries.sorted { $0.addedAt > $1.addedAt }
        all = sorted
        playing = sorted.filter { $0.status == .playing }
        statuses = Self.cardStatuses.map { status in
            let matching = sorted.filter { $0.status == status }
            return StatusSummary(status: status, count: matching.count, latest: matching.first?.game)
        }
    }
}

@MainActor
protocol BacklogViewModel: AnyObject, Observable {
    var state: LoadState<BacklogScreen> { get }
    func load() async
    /// Reloads after every library write. Runs until cancelled.
    func observeLibrary() async
}

@MainActor
@Observable
final class BacklogViewModelImpl: BacklogViewModel {
    private(set) var state: LoadState<BacklogScreen> = .loading
    @ObservationIgnored private let library: any LibraryRepository

    init(library: any LibraryRepository) {
        self.library = library
    }

    func load() async {
        do {
            let entries = try await library.entries()
            state = entries.isEmpty ? .empty : .loaded(BacklogScreen(entries: entries))
        } catch {
            state = .failed(UserFacingError(error))
        }
    }

    func observeLibrary() async {
        for await _ in library.changes() {
            await load()
        }
    }
}

@MainActor
@Observable
final class BacklogViewModelPreview: BacklogViewModel {
    var state: LoadState<BacklogScreen>

    init(state: LoadState<BacklogScreen>) {
        self.state = state
    }

    static var demo: BacklogViewModelPreview {
        BacklogViewModelPreview(state: .loaded(BacklogScreen(entries: PreviewFixtures.demoBacklog())))
    }

    func load() async {}
    func observeLibrary() async {}
}
