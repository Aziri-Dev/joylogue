import Foundation

/// A game in the backlog with its tracking state. A `Sendable` snapshot of `BacklogItemRecord`;
/// views and view models never see `@Model` objects.
nonisolated struct BacklogEntry: Identifiable, Hashable, Sendable {
    static let defaultProgressTotal = 100

    let id: UUID
    var game: Game
    var status: BacklogStatus
    var rating: Rating?
    var notes: String?
    var sourceURL: URL?
    var progressCurrent: Int
    var progressTotal: Int
    var addedAt: Date
    var startedAt: Date?
    var completedAt: Date?

    init(
        id: UUID = UUID(),
        game: Game,
        status: BacklogStatus,
        rating: Rating? = nil,
        notes: String? = nil,
        sourceURL: URL? = nil,
        progressCurrent: Int = 0,
        progressTotal: Int = BacklogEntry.defaultProgressTotal,
        addedAt: Date,
        startedAt: Date? = nil,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.game = game
        self.status = status
        self.rating = rating
        self.notes = notes
        self.sourceURL = sourceURL
        self.progressCurrent = progressCurrent
        self.progressTotal = progressTotal
        self.addedAt = addedAt
        self.startedAt = startedAt
        self.completedAt = completedAt
    }

    var gameID: Int { game.id }

    /// Progress as a whole percentage `0…100`.
    var progressPercent: Int {
        guard progressTotal > 0 else { return 0 }
        return Int((Double(progressCurrent) / Double(progressTotal) * 100).rounded())
    }

    var sourceKind: GameSourceKind { SourceClassifier.kind(for: sourceURL) }

    var transitionState: StatusTransition.State {
        StatusTransition.State(
            status: status,
            progressCurrent: progressCurrent,
            progressTotal: progressTotal,
            startedAt: startedAt,
            completedAt: completedAt
        )
    }

    mutating func apply(_ state: StatusTransition.State) {
        status = state.status
        progressCurrent = state.progressCurrent
        progressTotal = state.progressTotal
        startedAt = state.startedAt
        completedAt = state.completedAt
    }
}
