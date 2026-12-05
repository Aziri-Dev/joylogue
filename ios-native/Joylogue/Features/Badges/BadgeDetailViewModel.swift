import Foundation
import Observation

/// One badge (`app/(badges)/badge/[id].tsx`): its tiers, dates and progress.
@MainActor
protocol BadgeDetailViewModel: AnyObject, Observable {
    var state: LoadState<BadgeProgress> { get }
    func load() async
}

@MainActor
@Observable
final class BadgeDetailViewModelImpl: BadgeDetailViewModel {
    private(set) var state: LoadState<BadgeProgress> = .loading

    @ObservationIgnored private let badge: BadgeID
    @ObservationIgnored private let center: BadgeCenter

    init(badge: BadgeID, center: BadgeCenter) {
        self.badge = badge
        self.center = center
    }

    func load() async {
        do {
            let progress = try await center.progress().first { $0.id == badge }
            state = progress.map(LoadState.loaded) ?? .empty
        } catch {
            state = .failed(UserFacingError(error))
        }
    }
}

@MainActor
@Observable
final class BadgeDetailViewModelPreview: BadgeDetailViewModel {
    var state: LoadState<BadgeProgress>

    init(state: LoadState<BadgeProgress>) {
        self.state = state
    }

    static func demo(_ badge: BadgeID) -> BadgeDetailViewModelPreview {
        BadgeDetailViewModelPreview(state: BadgeProgress.demo.first { $0.id == badge }.map(LoadState.loaded) ?? .empty)
    }

    func load() async {}
}
