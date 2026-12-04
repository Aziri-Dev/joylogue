import Foundation

/// The status rules of `updateBacklogStatus` (plan §1.1 #2), as a pure function.
///
/// - Entering `playing` sets `startedAt` once.
/// - Entering `completed` sets `completedAt` once and sets progress to the total.
/// - Leaving a status never clears dates or progress.
///
/// New items use the same rules (`initial`), which fixes the Expo upsert path that reset dates
/// and progress when a game was saved again.
nonisolated enum StatusTransition {
    struct State: Equatable, Sendable {
        var status: BacklogStatus
        var progressCurrent: Int
        var progressTotal: Int
        var startedAt: Date?
        var completedAt: Date?

        init(
            status: BacklogStatus,
            progressCurrent: Int = 0,
            progressTotal: Int = BacklogEntry.defaultProgressTotal,
            startedAt: Date? = nil,
            completedAt: Date? = nil
        ) {
            self.status = status
            self.progressCurrent = progressCurrent
            self.progressTotal = progressTotal
            self.startedAt = startedAt
            self.completedAt = completedAt
        }
    }

    /// `state` after moving to `status` at `now`.
    static func apply(_ status: BacklogStatus, to state: State, now: Date) -> State {
        var next = state
        next.status = status
        switch status {
        case .playing:
            if next.startedAt == nil { next.startedAt = now }
        case .completed:
            if next.completedAt == nil { next.completedAt = now }
            next.progressCurrent = next.progressTotal
        case .wantToPlay, .shelved, .abandoned:
            break
        }
        return next
    }

    /// The state of a newly saved item.
    static func initial(_ status: BacklogStatus, now: Date, progressTotal: Int = BacklogEntry.defaultProgressTotal) -> State {
        apply(status, to: State(status: .wantToPlay, progressTotal: progressTotal), now: now)
    }

    /// Progress clamped to `0…total`. Changing progress never changes the status.
    static func progress(_ value: Int, total: Int) -> Int {
        min(max(value, 0), max(total, 0))
    }
}
