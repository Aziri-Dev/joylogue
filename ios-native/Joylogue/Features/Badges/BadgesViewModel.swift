import Foundation
import Observation

/// The badge gallery (`app/(badges)/badges.tsx`): every badge with its tier or progress.
@MainActor
protocol BadgesViewModel: AnyObject, Observable {
    var state: LoadState<[BadgeProgress]> { get }
    var filter: BadgeGalleryFilter { get set }
    var sort: BadgeGallerySort { get set }
    func load() async
    /// Reloads after library changes. Runs until cancelled.
    func observeLibrary() async
}

extension BadgesViewModel {
    var earnedCount: Int { state.value?.filter(\.isUnlocked).count ?? 0 }
    /// The loaded badges after the Status filter and the sort.
    var visibleBadges: [BadgeProgress] { sort.sorted((state.value ?? []).filter(filter.includes)) }
    var isFiltering: Bool { filter != .all || sort != .path }
}

@MainActor
@Observable
final class BadgesViewModelImpl: BadgesViewModel {
    private(set) var state: LoadState<[BadgeProgress]> = .loading
    var filter: BadgeGalleryFilter = .all
    var sort: BadgeGallerySort = .path

    @ObservationIgnored private let center: BadgeCenter
    @ObservationIgnored private let library: any LibraryRepository

    init(center: BadgeCenter, library: any LibraryRepository) {
        self.center = center
        self.library = library
    }

    func load() async {
        do {
            state = .loaded(try await center.progress())
        } catch {
            state = .failed(UserFacingError(error))
        }
    }

    func observeLibrary() async {
        for await _ in library.changes() {
            // The center stores new unlocks first; reload after it.
            await center.evaluate()
            await load()
        }
    }
}

@MainActor
@Observable
final class BadgesViewModelPreview: BadgesViewModel {
    var state: LoadState<[BadgeProgress]>
    var filter: BadgeGalleryFilter = .all
    var sort: BadgeGallerySort = .path

    init(state: LoadState<[BadgeProgress]>) {
        self.state = state
    }

    /// The demo backlog's progress, with what it earned unlocked.
    static var demo: BadgesViewModelPreview {
        BadgesViewModelPreview(state: .loaded(BadgeProgress.demo))
    }

    /// Nothing earned yet.
    static var fresh: BadgesViewModelPreview {
        BadgesViewModelPreview(state: .loaded(BadgeEngine.progress([:], unlockDates: [:])))
    }

    func load() async {}
    func observeLibrary() async {}
}

extension BadgeProgress {
    /// Progress of the demo backlog with its eligible tiers unlocked (previews).
    static var demo: [BadgeProgress] {
        let snapshot = BadgeEngine.snapshot(entries: PreviewFixtures.demoBacklog(), shareCount: 0)
        let dates = Dictionary(uniqueKeysWithValues: BadgeEngine.eligibleUnlocks(snapshot).map { ($0.key, Date(timeIntervalSince1970: 1_796_000_000)) })
        return BadgeEngine.progress(snapshot, unlockDates: dates)
    }
}
