import Foundation
import LinkPresentation

/// YouTube links use the keyless oEmbed endpoint (exact video title and channel); every other
/// link uses `LPMetadataProvider` (the page's Open Graph / `<title>`).
nonisolated struct LiveLinkMetadataService: LinkMetadataService {
    private struct OEmbed: Decodable {
        let title: String?
        let authorName: String?

        enum CodingKeys: String, CodingKey {
            case title
            case authorName = "author_name"
        }
    }

    let client: HTTPClient

    init(client: HTTPClient = HTTPClient()) {
        self.client = client
    }

    func metadata(for url: URL) async throws -> LinkMetadata {
        if SourceClassifier.kind(for: url) == .youtube {
            do {
                return try await youTubeMetadata(for: url)
            } catch HTTPClientError.offline {
                throw HTTPClientError.offline
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                // Private or removed videos answer 401/404: fall back to the page itself.
            }
        }
        let title = try await linkPresentationTitle(for: url)
        guard let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
            throw LinkMetadataError.noTitle
        }
        return LinkMetadata(title: title, authorName: nil)
    }

    static func oEmbedURL(for url: URL) -> URL? {
        var components = URLComponents(string: "https://www.youtube.com/oembed")
        components?.queryItems = [URLQueryItem(name: "url", value: url.absoluteString), URLQueryItem(name: "format", value: "json")]
        return components?.url
    }

    private func youTubeMetadata(for url: URL) async throws -> LinkMetadata {
        guard let endpoint = Self.oEmbedURL(for: url) else { throw LinkMetadataError.noTitle }
        let (data, _) = try await client.data(for: URLRequest(url: endpoint))
        let oEmbed = try JSONDecoder().decode(OEmbed.self, from: data)
        guard let title = oEmbed.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
            throw LinkMetadataError.noTitle
        }
        return LinkMetadata(title: title, authorName: oEmbed.authorName)
    }

    /// `LPMetadataProvider` isn't `Sendable`; it's created and used on the main actor and only
    /// the title leaves it.
    @MainActor
    private func linkPresentationTitle(for url: URL) async throws -> String? {
        let provider = LPMetadataProvider()
        provider.timeout = 12
        return try await provider.startFetchingMetadata(for: url).title
    }
}
