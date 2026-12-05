import Foundation

/// Resolves a link to IGDB games on device (plan §2.7): title (oEmbed / LinkPresentation) →
/// `GameTitleExtractor` → proxy search for up to three candidates → `TitleMatcher`. Matched and
/// needs-confirmation results are cached for 7 days. Throws `UserFacingError` when offline or
/// when the search fails, or `CancellationError`.
nonisolated protocol LinkResolver: Sendable {
    func resolve(_ url: URL) async throws -> LinkResolution
}

actor LinkResolverImpl: LinkResolver {
    static let cacheTTL: TimeInterval = 7 * 24 * 60 * 60
    /// The proxy's maximum page: IGDB can rank fan projects and DLC above an exact base game.
    static let searchLimit = 20

    private let metadata: any LinkMetadataService
    private let catalog: any GameCatalogRepository
    private let cache: any LinkResolutionCache
    private let now: @Sendable () -> Date

    init(
        metadata: any LinkMetadataService,
        catalog: any GameCatalogRepository,
        cache: any LinkResolutionCache,
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.metadata = metadata
        self.catalog = catalog
        self.cache = cache
        self.now = now
    }

    func resolve(_ url: URL) async throws -> LinkResolution {
        let key = url.absoluteString
        if let cached = await cache.value(for: key) {
            if now().timeIntervalSince(cached.resolvedAt) < Self.cacheTTL { return cached.resolution }
            await cache.remove(for: key)
        }

        let notFound = LinkResolution(status: .notFound, sourceURL: url, pageTitle: nil, query: nil, candidates: [])
        let page: LinkMetadata
        do {
            page = try await metadata.metadata(for: url)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if Task.isCancelled { throw CancellationError() }
            if UserFacingError(error) == .offline { throw UserFacingError.offline }
            // No title (or the page failed): Search, keeping the link.
            return notFound
        }

        let detection = GameTitleExtractor.detect(title: page.title, authorName: page.authorName)
        guard let query = detection.primary else {
            return LinkResolution(status: .notFound, sourceURL: url, pageTitle: page.title, query: nil, candidates: [])
        }

        var games: [Game] = []
        for candidate in detection.candidates.prefix(GameTitleExtractor.maxCandidates) {
            games = try await catalog.search(query: candidate, limit: Self.searchLimit, offset: 0)
            if !games.isEmpty { break }
        }
        let ranked = TitleMatcher.rank(games, titles: detection.candidates, platformHint: detection.platformHint)
        let status: LinkResolution.Status = if let best = ranked.first {
            TitleMatcher.isExactMatch(best, titles: detection.candidates) ? .matched : .needsConfirmation
        } else {
            .notFound
        }
        let resolution = LinkResolution(status: status, sourceURL: url, pageTitle: page.title, query: query, candidates: ranked)
        if status != .notFound {
            await cache.store(CachedLinkResolution(resolution: resolution, resolvedAt: now()), for: key)
        }
        return resolution
    }
}
