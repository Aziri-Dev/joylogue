import Foundation
import SwiftData

/// `LibraryRepository` on SwiftData. A `@ModelActor`, so all store access happens off the main
/// actor on the actor's own context; callers only ever receive `BacklogEntry` values.
@ModelActor
actor SwiftDataLibraryRepository: LibraryRepository {
    private nonisolated let broadcaster = LibraryChangeBroadcaster()

    private func now() -> Date { .now }

    nonisolated func changes() -> AsyncStream<LibraryChange> {
        broadcaster.stream()
    }

    func entries() throws -> [BacklogEntry] {
        let descriptor = FetchDescriptor<BacklogItemRecord>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)])
        do {
            return try modelContext.fetch(descriptor).compactMap(\.entry)
        } catch {
            throw LibraryError.storage
        }
    }

    func entry(gameID: Int) throws -> BacklogEntry? {
        try gameRecord(id: gameID)?.backlogItem?.entry
    }

    @discardableResult
    func save(_ game: Game, status: BacklogStatus, sourceURL: URL?) throws -> BacklogEntry {
        let date = now()
        let record: GameRecord
        if let existing = try gameRecord(id: game.id) {
            existing.update(from: game, at: date)
            record = existing
        } else {
            record = GameRecord(game: game, updatedAt: date)
            modelContext.insert(record)
        }

        let entry: BacklogEntry
        if let item = record.backlogItem, var existing = item.entry {
            existing.apply(StatusTransition.apply(status, to: existing.transitionState, now: date))
            if let sourceURL { existing.sourceURL = sourceURL }
            item.apply(existing)
            entry = existing
        } else {
            var created = BacklogEntry(game: record.game, status: status, sourceURL: sourceURL, addedAt: date)
            created.apply(StatusTransition.initial(status, now: date))
            let item = BacklogItemRecord(entry: created, game: record)
            modelContext.insert(item)
            record.backlogItem = item
            entry = created
        }
        try persist()
        broadcaster.send(.saved(gameID: game.id))
        return entry
    }

    func remove(gameID: Int) throws {
        guard let record = try gameRecord(id: gameID) else { return }
        if let item = record.backlogItem { modelContext.delete(item) }
        modelContext.delete(record)
        try persist()
        broadcaster.send(.removed(gameID: gameID))
    }

    @discardableResult
    func updateStatus(gameID: Int, to status: BacklogStatus) throws -> BacklogEntry {
        try mutate(gameID: gameID) { entry, date in
            entry.apply(StatusTransition.apply(status, to: entry.transitionState, now: date))
        }
    }

    @discardableResult
    func updateProgress(gameID: Int, current: Int) throws -> BacklogEntry {
        try mutate(gameID: gameID) { entry, _ in
            entry.progressCurrent = StatusTransition.progress(current, total: entry.progressTotal)
        }
    }

    @discardableResult
    func updateRating(gameID: Int, to rating: Rating?) throws -> BacklogEntry {
        try mutate(gameID: gameID) { entry, _ in
            entry.rating = rating
        }
    }

    func replaceAll(with entries: [BacklogEntry]) throws {
        do {
            try modelContext.delete(model: BacklogItemRecord.self)
            try modelContext.delete(model: GameRecord.self)
            let date = now()
            for entry in entries {
                let game = GameRecord(game: entry.game, updatedAt: date)
                modelContext.insert(game)
                let item = BacklogItemRecord(entry: entry, game: game)
                modelContext.insert(item)
                game.backlogItem = item
            }
        } catch {
            modelContext.rollback()
            throw LibraryError.storage
        }
        try persist()
        broadcaster.send(.reset)
    }

    // MARK: - Private

    private func mutate(gameID: Int, _ change: (inout BacklogEntry, Date) -> Void) throws -> BacklogEntry {
        guard let item = try gameRecord(id: gameID)?.backlogItem, var entry = item.entry else {
            throw LibraryError.notInBacklog(gameID: gameID)
        }
        change(&entry, now())
        item.apply(entry)
        try persist()
        broadcaster.send(.updated(gameID: gameID))
        return entry
    }

    private func gameRecord(id: Int) throws -> GameRecord? {
        var descriptor = FetchDescriptor<GameRecord>(predicate: #Predicate { $0.igdbId == id })
        descriptor.fetchLimit = 1
        do {
            return try modelContext.fetch(descriptor).first
        } catch {
            throw LibraryError.storage
        }
    }

    private func persist() throws {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw LibraryError.storage
        }
    }
}
