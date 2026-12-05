import Foundation

/// A link's title as the page (or YouTube) reports it.
nonisolated struct LinkMetadata: Equatable, Sendable {
    var title: String
    /// The channel or site name when known (YouTube oEmbed `author_name`).
    var authorName: String?
}

nonisolated enum LinkMetadataError: Error, Equatable, Sendable {
    /// The page has no usable title.
    case noTitle
}

/// Fetches a link's title on device (plan §2.7 step 2). Implemented by
/// `LiveLinkMetadataService` (YouTube oEmbed, else `LPMetadataProvider`) and, under
/// `-stubNetwork`, `FixtureLinkMetadataService`.
nonisolated protocol LinkMetadataService: Sendable {
    func metadata(for url: URL) async throws -> LinkMetadata
}
