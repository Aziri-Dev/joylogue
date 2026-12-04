import Foundation
import OSLog
import SwiftData

/// Builds the SwiftData container (plan §2.3). There are no migrations: if the store can't be
/// opened it is deleted and recreated, and `-resetStore` wipes it on launch.
nonisolated enum ModelContainerFactory {
    enum Storage: Equatable, Sendable {
        /// Tests, previews and `-uiTesting`.
        case inMemory
        /// The app's store, optionally wiped first (`-resetStore`).
        case onDisk(url: URL, reset: Bool)
    }

    static let schema = Schema([GameRecord.self, BacklogItemRecord.self])

    private static let logger = Logger(subsystem: "com.andyaziri.joylogue", category: "persistence")

    static var defaultStoreURL: URL {
        URL.applicationSupportDirectory.appending(path: "Joylogue.store")
    }

    static func make(_ storage: Storage) -> ModelContainer {
        switch storage {
        case .inMemory:
            return makeInMemory()
        case .onDisk(let url, let reset):
            if reset { deleteStore(at: url) }
            do {
                return try makeOnDisk(url: url)
            } catch {
                logger.error("Store failed to open; recreating it. \(String(describing: error), privacy: .public)")
                deleteStore(at: url)
                do {
                    return try makeOnDisk(url: url)
                } catch {
                    logger.fault("Store failed again; falling back to memory. \(String(describing: error), privacy: .public)")
                    return makeInMemory()
                }
            }
        }
    }

    static func makeInMemory() -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("An in-memory SwiftData container must always open: \(error)")
        }
    }

    private static func makeOnDisk(url: URL) throws -> ModelContainer {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let configuration = ModelConfiguration(schema: schema, url: url)
        return try ModelContainer(for: schema, configurations: configuration)
    }

    /// Deletes the store and its SQLite side files.
    static func deleteStore(at url: URL) {
        for suffix in ["", "-shm", "-wal"] {
            let file = URL(filePath: url.path() + suffix)
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// Replaces the container's contents with `entries` (`-seed demo|empty`). Runs before any
    /// repository uses the container.
    static func seed(_ entries: [BacklogEntry], into container: ModelContainer, now: Date = .now) throws {
        let context = ModelContext(container)
        try context.delete(model: GameRecord.self)
        try context.delete(model: BacklogItemRecord.self)
        for entry in entries {
            let game = GameRecord(game: entry.game, updatedAt: now)
            context.insert(game)
            let item = BacklogItemRecord(entry: entry, game: game)
            context.insert(item)
            game.backlogItem = item
        }
        try context.save()
    }
}
