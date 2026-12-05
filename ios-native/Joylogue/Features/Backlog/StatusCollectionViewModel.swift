import Foundation
import Observation

struct CollectionContent: Equatable {
    /// After search, filters and sort.
    var visible: [BacklogEntry]
    /// Games in the collection before search and filters.
    var total: Int
}

@MainActor
protocol StatusCollectionViewModel: AnyObject, Observable {
    /// `nil` for "All games".
    var status: BacklogStatus? { get }
    /// `.empty` when the collection has no games at all.
    var state: LoadState<CollectionContent> { get }
    var searchText: String { get set }
    var filters: CollectionFilters { get set }
    var layout: CollectionLayout { get set }
    var haptic: HapticEvent? { get }
    /// The list card for this status (`nil` for "All games", an empty list or until rendered).
    var shareCard: ShareCard? { get }

    func load() async
    func observeLibrary() async
    /// Renders `shareCard` from the games on screen (called when they change).
    func prepareShareCard() async
    func remove(gameID: Int) async
    func setStatus(_ status: BacklogStatus, gameID: Int) async
}

extension StatusCollectionViewModel {
    var title: LocalizedStringResource { status?.label ?? "All games" }

    /// The list a status collection shares ("Playing now" for Playing).
    var shareList: ShareList? { status.map(ShareList.init(collection:)) }
}

@MainActor
@Observable
final class StatusCollectionViewModelImpl: StatusCollectionViewModel {
    let status: BacklogStatus?
    var searchText = ""
    var filters = CollectionFilters()
    var layout = CollectionLayout.grid
    private(set) var haptic: HapticEvent?
    private(set) var shareCard: ShareCard?
    private var entries: LoadState<[BacklogEntry]> = .loading

    @ObservationIgnored private let library: any LibraryRepository
    @ObservationIgnored private let toasts: ToastCenter
    @ObservationIgnored private let shareCards: ShareCardRenderer?

    init(status: BacklogStatus?, library: any LibraryRepository, toasts: ToastCenter, shareCards: ShareCardRenderer? = nil) {
        self.status = status
        self.library = library
        self.toasts = toasts
        self.shareCards = shareCards
    }

    func prepareShareCard() async {
        guard let shareCards, let list = shareList else { return }
        let card = await shareCards.listCard(list, entries: state.value?.visible ?? [])
        guard !Task.isCancelled else { return }
        shareCard = card
    }

    var state: LoadState<CollectionContent> {
        switch entries {
        case .loading: .loading
        case .empty: .empty
        case .failed(let error): .failed(error)
        case .loaded(let entries):
            .loaded(CollectionContent(visible: filters.apply(to: entries, query: searchText), total: entries.count))
        }
    }

    func load() async {
        do {
            let all = try await library.entries()
            let matching = status.map { status in all.filter { $0.status == status } } ?? all
            entries = matching.isEmpty ? .empty : .loaded(matching)
        } catch {
            entries = .failed(UserFacingError(error))
        }
    }

    func observeLibrary() async {
        for await _ in library.changes() {
            await load()
        }
    }

    func remove(gameID: Int) async {
        do {
            try await library.remove(gameID: gameID)
            haptic = HapticEvent(.removed)
            toasts.show("Removed from backlog")
            await load()
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to remove game", style: .failure)
        }
    }

    func setStatus(_ newStatus: BacklogStatus, gameID: Int) async {
        guard let current = entries.value?.first(where: { $0.gameID == gameID }), current.status != newStatus else { return }
        do {
            try await library.updateStatus(gameID: gameID, to: newStatus)
            haptic = HapticEvent(newStatus == .playing ? .startPlaying : .selection)
            await load()
        } catch {
            haptic = HapticEvent(.failure)
            toasts.show("Unable to update status", style: .failure)
        }
    }
}

@MainActor
@Observable
final class StatusCollectionViewModelPreview: StatusCollectionViewModel {
    let status: BacklogStatus?
    var state: LoadState<CollectionContent>
    var searchText = ""
    var filters = CollectionFilters()
    var layout: CollectionLayout
    var haptic: HapticEvent?
    var shareCard: ShareCard?

    init(status: BacklogStatus?, state: LoadState<CollectionContent>, layout: CollectionLayout = .grid) {
        self.status = status
        self.state = state
        self.layout = layout
        if let status, state.value?.visible.isEmpty == false {
            let list = ShareList(collection: status)
            shareCard = .preview(title: String(localized: list.title), link: list.deepLink.url)
        }
    }

    func prepareShareCard() async {}

    static func demo(_ status: BacklogStatus?, layout: CollectionLayout = .grid) -> StatusCollectionViewModelPreview {
        let entries = PreviewFixtures.demoBacklog().filter { status == nil || $0.status == status }
        return StatusCollectionViewModelPreview(
            status: status,
            state: .loaded(CollectionContent(visible: entries, total: entries.count)),
            layout: layout
        )
    }

    func load() async {}
    func observeLibrary() async {}
    func remove(gameID: Int) async {}
    func setStatus(_ status: BacklogStatus, gameID: Int) async {}
}
