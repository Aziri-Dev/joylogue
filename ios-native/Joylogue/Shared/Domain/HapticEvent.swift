import Foundation

/// A haptic moment from plan §3.5, emitted by view models and played by views with
/// `.sensoryFeedback`. Each event is unique, so repeating the same kind still triggers.
/// View models emit events only after a write succeeded and only when a value really changed.
nonisolated struct HapticEvent: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// Saved, progress saved, completed.
        case success
        /// Status changed, rating half-step, progress every 10 %.
        case selection
        /// Start playing.
        case startPlaying
        /// Tonight's Pick shuffle.
        case shuffle
        /// Progress detents at 25/50/75/100 %.
        case detent
        /// Removed from the backlog.
        case removed
        case failure
    }

    let id = UUID()
    let kind: Kind

    init(_ kind: Kind) {
        self.kind = kind
    }
}
