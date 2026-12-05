import Foundation

/// Titles from `Fixtures/link-metadata.json` (bundled with the app) for `-stubNetwork`, UI
/// tests and previews. Unknown links have no title, like a page without one.
nonisolated struct FixtureLinkMetadataService: LinkMetadataService {
    private struct Fixture: Decodable {
        struct Link: Decodable {
            let url: URL
            let title: String
            let authorName: String?
        }

        let links: [Link]
    }

    let bundle: Bundle

    init(bundle: Bundle) {
        self.bundle = bundle
    }

    func metadata(for url: URL) async throws -> LinkMetadata {
        let fileURL = bundle.url(forResource: "link-metadata", withExtension: "json", subdirectory: "Fixtures")
            ?? bundle.url(forResource: "link-metadata", withExtension: "json")
        guard let fileURL, let fixture = try? JSONDecoder().decode(Fixture.self, from: Data(contentsOf: fileURL)),
              let link = fixture.links.first(where: { Self.key($0.url) == Self.key(url) })
        else { throw LinkMetadataError.noTitle }
        return LinkMetadata(title: link.title, authorName: link.authorName)
    }

    /// Scheme-less, lower-cased host, no trailing slash.
    private static func key(_ url: URL) -> String {
        let host = (url.host() ?? "").lowercased()
        var path = url.path()
        if path.hasSuffix("/") { path.removeLast() }
        return host + path + (url.query().map { "?\($0)" } ?? "")
    }
}
