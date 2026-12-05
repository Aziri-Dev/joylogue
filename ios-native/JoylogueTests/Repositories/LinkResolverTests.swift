import Foundation
import Synchronization
import Testing
@testable import Joylogue

/// A scripted `LinkMetadataService` that counts its calls.
nonisolated final class FakeLinkMetadata: LinkMetadataService {
    private let state: Mutex<(result: Result<LinkMetadata, any Error>, calls: Int)>

    init(_ result: Result<LinkMetadata, any Error>) {
        state = Mutex((result, 0))
    }

    convenience init(title: String, authorName: String? = nil) {
        self.init(.success(LinkMetadata(title: title, authorName: authorName)))
    }

    var calls: Int { state.withLock { $0.calls } }

    func metadata(for url: URL) async throws -> LinkMetadata {
        try state.withLock { state in
            state.calls += 1
            return try state.result.get()
        }
    }
}

struct LinkResolverTests {
    private let url = URL(string: "https://www.youtube.com/watch?v=91t0ha9x0AE")!
    private let hades = Game(id: 113112, name: "Hades", platforms: ["PC (Microsoft Windows)", "Nintendo Switch"])
    private let hadesPC = Game(id: 80529, name: "Hades", platforms: ["PC (Microsoft Windows)"])
    private let hadesII = Game(id: 228525, name: "Hades II", platforms: ["Nintendo Switch 2"])

    private func makeResolver(
        metadata: FakeLinkMetadata,
        catalog: FakeCatalog,
        cache: InMemoryLinkResolutionCache = InMemoryLinkResolutionCache(),
        clock: TestClock = TestClock()
    ) -> LinkResolverImpl {
        LinkResolverImpl(metadata: metadata, catalog: catalog, cache: cache, now: clock.now)
    }

    @Test func `matches the exact title and prefers the platform hint`() async throws {
        let catalog = FakeCatalog()
        catalog.setResults([hadesII, hadesPC, hades], for: "Hades")
        let resolver = makeResolver(metadata: FakeLinkMetadata(title: "Hades - Nintendo Switch Launch Trailer"), catalog: catalog)
        let resolution = try await resolver.resolve(url)
        #expect(resolution.status == .matched)
        #expect(resolution.match?.id == 113112)
        #expect(resolution.candidates.map(\.id) == [113112, 80529, 228525])
        #expect(resolution.query == "Hades")
        #expect(resolution.sourceURL == url)
        #expect(catalog.searches.map(\.query) == ["Hades"])
    }

    @Test func `needs confirmation without an exact title`() async throws {
        let catalog = FakeCatalog()
        catalog.setResults([hadesII, hades], for: "the roguelike everyone keeps talking about")
        let resolver = makeResolver(metadata: FakeLinkMetadata(title: "the roguelike everyone keeps talking about #gaming"), catalog: catalog)
        let resolution = try await resolver.resolve(url)
        #expect(resolution.status == .needsConfirmation)
        #expect(resolution.match == nil)
        #expect(resolution.candidates.map(\.id) == [228525, 113112])
    }

    @Test func `tries the next candidate when a search is empty`() async throws {
        let catalog = FakeCatalog()
        catalog.setResults([], for: "Cyberpunk 2077: Phantom Liberty")
        catalog.setResults([Game(id: 1877, name: "Cyberpunk 2077")], for: "Cyberpunk 2077")
        let resolver = makeResolver(metadata: FakeLinkMetadata(title: "Cyberpunk 2077: Phantom Liberty - Official Trailer"), catalog: catalog)
        let resolution = try await resolver.resolve(url)
        #expect(catalog.searchedQueries == ["Cyberpunk 2077: Phantom Liberty", "Cyberpunk 2077"])
        #expect(resolution.status == .matched, "The alternate title is exact")
        #expect(resolution.match?.id == 1877)
    }

    @Test func `searches at most three candidates`() async throws {
        let catalog = FakeCatalog()
        let resolver = makeResolver(metadata: FakeLinkMetadata(title: "Hollow Knight: Silksong - Team Cherry #silksong #metroidvania"), catalog: catalog)
        let resolution = try await resolver.resolve(url)
        #expect(catalog.searches.count == 3)
        #expect(resolution.status == .notFound)
        #expect(resolution.query == "Hollow Knight: Silksong")
    }

    @Test func `a page without a title is not found and keeps the link`() async throws {
        let catalog = FakeCatalog()
        let resolver = makeResolver(metadata: FakeLinkMetadata(.failure(LinkMetadataError.noTitle)), catalog: catalog)
        let resolution = try await resolver.resolve(url)
        #expect(resolution == LinkResolution(status: .notFound, sourceURL: url, pageTitle: nil, query: nil, candidates: []))
        #expect(catalog.searches.isEmpty)
    }

    @Test func `a title that is only noise is not found`() async throws {
        let resolver = makeResolver(metadata: FakeLinkMetadata(title: "Official Trailer | 4K"), catalog: FakeCatalog())
        let resolution = try await resolver.resolve(url)
        #expect(resolution.status == .notFound)
        #expect(resolution.query == nil)
        #expect(resolution.pageTitle == "Official Trailer | 4K")
    }

    @Test func `offline throws instead of falling back`() async {
        let resolver = makeResolver(metadata: FakeLinkMetadata(.failure(HTTPClientError.offline)), catalog: FakeCatalog())
        await #expect(throws: UserFacingError.offline) { try await resolver.resolve(url) }
    }

    @Test func `a failed search throws its user-facing error`() async {
        let catalog = FakeCatalog()
        catalog.fail(with: .rateLimited)
        let resolver = makeResolver(metadata: FakeLinkMetadata(title: "Hades - Launch Trailer"), catalog: catalog)
        await #expect(throws: UserFacingError.rateLimited) { try await resolver.resolve(url) }
    }

    @Test func `caches results for seven days`() async throws {
        let catalog = FakeCatalog()
        catalog.setResults([hades], for: "Hades")
        let metadata = FakeLinkMetadata(title: "Hades - Launch Trailer")
        let clock = TestClock()
        let cache = InMemoryLinkResolutionCache()
        let resolver = makeResolver(metadata: metadata, catalog: catalog, cache: cache, clock: clock)

        let first = try await resolver.resolve(url)
        clock.advance(by: LinkResolverImpl.cacheTTL - 1)
        let cached = try await resolver.resolve(url)
        #expect(cached == first)
        #expect(metadata.calls == 1)
        #expect(catalog.searches.count == 1)

        clock.advance(by: 2)
        _ = try await resolver.resolve(url)
        #expect(metadata.calls == 2, "Expired after 7 days")
        #expect(catalog.searches.count == 2)
        #expect(await cache.value(for: url.absoluteString)?.resolvedAt == clock.now(), "Re-cached")
    }

    @Test func `does not cache not-found results`() async throws {
        let metadata = FakeLinkMetadata(title: "Hades - Launch Trailer")
        let cache = InMemoryLinkResolutionCache()
        let resolver = makeResolver(metadata: metadata, catalog: FakeCatalog(), cache: cache)
        _ = try await resolver.resolve(url)
        _ = try await resolver.resolve(url)
        #expect(metadata.calls == 2)
        #expect(await cache.value(for: url.absoluteString) == nil)
    }

    @Test func `the file cache survives a new instance`() async throws {
        let fileURL = URL.temporaryDirectory.appending(path: "link-cache-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: fileURL) }
        let value = CachedLinkResolution(
            resolution: LinkResolution(status: .matched, sourceURL: url, pageTitle: "Hades", query: "Hades", candidates: [hades]),
            resolvedAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
        await FileLinkResolutionCache(fileURL: fileURL).store(value, for: "key")
        #expect(await FileLinkResolutionCache(fileURL: fileURL).value(for: "key") == value)
        await FileLinkResolutionCache(fileURL: fileURL).removeAll()
        #expect(await FileLinkResolutionCache(fileURL: fileURL).value(for: "key") == nil)
    }

    @Test func `the fixture service answers recorded links only`() async throws {
        let service = FixtureLinkMetadataService(bundle: .main)
        let metadata = try await service.metadata(for: url)
        #expect(metadata.title == "Hades - Nintendo Switch Launch Trailer")
        await #expect(throws: LinkMetadataError.noTitle) {
            try await service.metadata(for: URL(string: "https://example.com/unknown")!)
        }
    }

    @Test func `builds the YouTube oEmbed request`() throws {
        let link = try #require(URL(string: "https://www.youtube.com/watch?v=91t0ha9x0AE&t=42"))
        let endpoint = try #require(LiveLinkMetadataService.oEmbedURL(for: link))
        let components = try #require(URLComponents(url: endpoint, resolvingAgainstBaseURL: false))
        #expect(components.host == "www.youtube.com")
        #expect(components.path == "/oembed")
        #expect(components.queryItems == [URLQueryItem(name: "url", value: link.absoluteString), URLQueryItem(name: "format", value: "json")])
    }
}

struct LinkInputTests {
    @Test(arguments: [
        ("https://www.youtube.com/watch?v=abc", "https://www.youtube.com/watch?v=abc"),
        ("  youtu.be/abc  ", "https://youtu.be/abc"),
        ("Watch this! https://www.tiktok.com/@a/video/1 so good", "https://www.tiktok.com/@a/video/1"),
        ("(https://store.steampowered.com/app/1145360/Hades/).", "https://store.steampowered.com/app/1145360/Hades/"),
        ("HTTP://Example.com/x", "HTTP://Example.com/x"),
    ])
    func `accepts web links`(input: String, expected: String) {
        #expect(LinkInput.normalizedURL(from: input)?.absoluteString == expected)
    }

    @Test(arguments: ["", "hades", "two words", "ftp://example.com", "mailto:a@b.com", "https://user:pw@example.com", "https://localhost/x", "joylogue-swift://game/1"])
    func `rejects everything else`(input: String) {
        #expect(LinkInput.normalizedURL(from: input) == nil)
    }
}
