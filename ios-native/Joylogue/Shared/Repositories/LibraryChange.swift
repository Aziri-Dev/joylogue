import Foundation
import Synchronization

/// What changed in the library, so screens can refresh after a write (plan §2.2).
nonisolated enum LibraryChange: Equatable, Sendable {
    case saved(gameID: Int)
    case updated(gameID: Int)
    case removed(gameID: Int)
    /// The whole library was replaced (Settings → Reset demo data).
    case reset
}

/// Fans one change out to every subscriber. Each `stream()` call returns a new stream that ends
/// when its consumer is cancelled.
nonisolated final class LibraryChangeBroadcaster: Sendable {
    private let continuations = Mutex<[UUID: AsyncStream<LibraryChange>.Continuation]>([:])

    func stream() -> AsyncStream<LibraryChange> {
        let (stream, continuation) = AsyncStream.makeStream(of: LibraryChange.self, bufferingPolicy: .bufferingNewest(16))
        let id = UUID()
        continuations.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.continuations.withLock { _ = $0.removeValue(forKey: id) }
        }
        return stream
    }

    func send(_ change: LibraryChange) {
        let current = continuations.withLock { Array($0.values) }
        for continuation in current { continuation.yield(change) }
    }
}
