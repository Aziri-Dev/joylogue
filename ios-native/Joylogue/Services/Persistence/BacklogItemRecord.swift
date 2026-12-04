import Foundation
import SwiftData

/// `backlog_items` table (plan §2.3). At most one per game. `recommendation_json` is dropped.
@Model
final class BacklogItemRecord {
    #Unique<BacklogItemRecord>([\.id])

    var id: UUID
    var game: GameRecord?
    var statusRaw: String
    /// 0.5…5 in half steps, or `nil` when unrated.
    var rating: Double?
    var notes: String?
    var sourceURL: URL?
    var progressCurrent: Int
    var progressTotal: Int
    var addedAt: Date
    var startedAt: Date?
    var completedAt: Date?

    init(entry: BacklogEntry, game: GameRecord) {
        id = entry.id
        self.game = game
        statusRaw = entry.status.rawValue
        rating = entry.rating?.value
        notes = entry.notes
        sourceURL = entry.sourceURL
        progressCurrent = entry.progressCurrent
        progressTotal = entry.progressTotal
        addedAt = entry.addedAt
        startedAt = entry.startedAt
        completedAt = entry.completedAt
    }

    var status: BacklogStatus {
        BacklogStatus(rawValue: statusRaw) ?? .wantToPlay
    }

    /// Writes every mutable field of `entry` back to the record.
    func apply(_ entry: BacklogEntry) {
        statusRaw = entry.status.rawValue
        rating = entry.rating?.value
        notes = entry.notes
        sourceURL = entry.sourceURL
        progressCurrent = entry.progressCurrent
        progressTotal = entry.progressTotal
        startedAt = entry.startedAt
        completedAt = entry.completedAt
    }

    /// A `Sendable` snapshot, or `nil` for an orphaned item.
    var entry: BacklogEntry? {
        guard let game else { return nil }
        return BacklogEntry(
            id: id,
            game: game.game,
            status: status,
            rating: rating.map(Rating.init),
            notes: notes,
            sourceURL: sourceURL,
            progressCurrent: progressCurrent,
            progressTotal: progressTotal,
            addedAt: addedAt,
            startedAt: startedAt,
            completedAt: completedAt
        )
    }
}
