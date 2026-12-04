import Foundation

nonisolated enum LibraryError: Error, Equatable, Sendable {
    /// The game isn't in the backlog (it was removed elsewhere).
    case notInBacklog(gameID: Int)
    /// The store failed to read or write.
    case storage
}

/// The local backlog (plan §2.2). Returns `Sendable` snapshots only, never `@Model` objects.
nonisolated protocol LibraryRepository: Sendable {
    /// Every entry, most recently added first.
    func entries() async throws -> [BacklogEntry]
    func entry(gameID: Int) async throws -> BacklogEntry?
    /// Upserts the game and creates its backlog item. Saving a game that is already in the
    /// backlog refreshes its metadata and applies `status` through `StatusTransition`.
    @discardableResult
    func save(_ game: Game, status: BacklogStatus, sourceURL: URL?) async throws -> BacklogEntry
    /// Removes the game and (by cascade) its backlog item.
    func remove(gameID: Int) async throws
    @discardableResult
    func updateStatus(gameID: Int, to status: BacklogStatus) async throws -> BacklogEntry
    @discardableResult
    func updateProgress(gameID: Int, current: Int) async throws -> BacklogEntry
    @discardableResult
    func updateRating(gameID: Int, to rating: Rating?) async throws -> BacklogEntry
    /// Replaces the whole library with `entries` (Settings → Reset demo data).
    func replaceAll(with entries: [BacklogEntry]) async throws
    /// A new stream of changes for each caller.
    func changes() -> AsyncStream<LibraryChange>
}
