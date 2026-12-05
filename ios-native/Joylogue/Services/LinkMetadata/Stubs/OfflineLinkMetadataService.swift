import Foundation

/// Every link fails as offline (`-simulateOffline`).
nonisolated struct OfflineLinkMetadataService: LinkMetadataService {
    func metadata(for url: URL) async throws -> LinkMetadata {
        throw HTTPClientError.offline
    }
}
