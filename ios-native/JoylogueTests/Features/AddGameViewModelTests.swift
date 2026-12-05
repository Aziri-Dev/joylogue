import SwiftUI
import Foundation
import Synchronization
import Testing
@testable import Joylogue

/// A `LinkResolver` returning a scripted result.
nonisolated final class FakeLinkResolver: LinkResolver {
    private let state: Mutex<(result: Result<LinkResolution, any Error>?, urls: [URL])>

    init(_ result: Result<LinkResolution, any Error>? = nil) {
        state = Mutex((result, []))
    }

    var resolvedURLs: [URL] { state.withLock { $0.urls } }

    func resolve(_ url: URL) async throws -> LinkResolution {
        let result = state.withLock { state in
            state.urls.append(url)
            return state.result
        }
        guard let result else { return LinkResolution(status: .notFound, sourceURL: url, pageTitle: nil, query: nil, candidates: []) }
        return try result.get()
    }
}

@MainActor
struct AddGameViewModelTests {
    private let url = URL(string: "https://www.youtube.com/watch?v=91t0ha9x0AE")!
    private let hades = PreviewFixtures.hades
    private let witcher = Game(id: 1942, name: "The Witcher 3: Wild Hunt")

    private func resolution(_ status: LinkResolution.Status, _ candidates: [Game], query: String? = "Hades") -> LinkResolution {
        LinkResolution(status: status, sourceURL: url, pageTitle: "Hades - Launch Trailer", query: query, candidates: candidates)
    }

    private func makeViewModel(
        resolver: FakeLinkResolver,
        library: SwiftDataLibraryRepository? = nil,
        initialURL: URL? = nil
    ) throws -> AddGameViewModelImpl {
        AddGameViewModelImpl(initialURL: initialURL, resolver: resolver, library: try library ?? makeLibrary(), toasts: ToastCenter())
    }

    @Test func `rejects an invalid link without resolving`() async throws {
        let resolver = FakeLinkResolver()
        let viewModel = try makeViewModel(resolver: resolver)
        viewModel.link = "not a link"
        let fallback = await viewModel.resolve()
        #expect(fallback == nil)
        #expect(viewModel.inputError == .invalidLink)
        #expect(viewModel.phase == .input)
        #expect(resolver.resolvedURLs.isEmpty)
        viewModel.link = "youtu.be/x"
        #expect(viewModel.inputError == nil, "Typing clears the error")
    }

    @Test func `pasting takes the first valid link`() throws {
        let viewModel = try makeViewModel(resolver: FakeLinkResolver())
        viewModel.paste(["hello", "look https://youtu.be/abc!"])
        #expect(viewModel.link == "https://youtu.be/abc")
        #expect(viewModel.inputError == nil)
        viewModel.paste(["nothing here"])
        #expect(viewModel.inputError == .noLinkOnClipboard)
        #expect(viewModel.link == "https://youtu.be/abc", "A failed paste keeps the field")
    }

    @Test func `a match shows the game found`() async throws {
        let viewModel = try makeViewModel(resolver: FakeLinkResolver(.success(resolution(.matched, [hades, witcher]))))
        viewModel.link = url.absoluteString
        #expect(await viewModel.resolve() == nil)
        guard case .result(let result) = viewModel.phase else { Issue.record("Expected a result"); return }
        #expect(result.confirmed == hades)
        #expect(result.source?.name == "YouTube")
        #expect(viewModel.title == "Game found")
    }

    @Test func `adding saves the game with the link as its source`() async throws {
        let library = try makeLibrary()
        let viewModel = try makeViewModel(resolver: FakeLinkResolver(.success(resolution(.matched, [hades]))), library: library)
        viewModel.link = url.absoluteString
        _ = await viewModel.resolve()
        await viewModel.add(hades)
        let entry = try #require(try await library.entry(gameID: hades.id))
        #expect(entry.sourceURL == url)
        #expect(entry.status == .wantToPlay)
        #expect(SourceClassifier.source(for: entry.sourceURL)?.name == "YouTube")
        #expect(viewModel.savedGameIDs.contains(hades.id))
        #expect(viewModel.savingGameID == nil)
    }

    @Test func `games already in the backlog show as saved and aren't saved again`() async throws {
        let library = try makeLibrary()
        try await library.save(hades, status: .completed, sourceURL: nil)
        let viewModel = try makeViewModel(resolver: FakeLinkResolver(.success(resolution(.matched, [hades]))), library: library)
        viewModel.link = url.absoluteString
        _ = await viewModel.resolve()
        #expect(viewModel.savedGameIDs == [hades.id])
        await viewModel.add(hades)
        #expect(try await library.entry(gameID: hades.id)?.status == .completed, "Unchanged")
    }

    @Test func `candidates can be picked, confirmed and left`() async throws {
        let library = try makeLibrary()
        let viewModel = try makeViewModel(resolver: FakeLinkResolver(.success(resolution(.needsConfirmation, [hades, witcher]))), library: library)
        viewModel.link = url.absoluteString
        _ = await viewModel.resolve()
        #expect(viewModel.title == "Possible matches")
        guard case .result(let list) = viewModel.phase else { Issue.record("Expected candidates"); return }
        #expect(list.confirmed == nil)

        viewModel.choose(witcher)
        #expect(viewModel.title == "Confirm game")
        guard case .result(let picked) = viewModel.phase else { return }
        #expect(picked.confirmed == witcher)
        await viewModel.add(witcher)
        #expect(try await library.entry(gameID: witcher.id)?.sourceURL == url)

        viewModel.showCandidates()
        #expect(viewModel.title == "Possible matches")
        #expect(viewModel.searchInstead() == LinkSearchFallback(query: "Hades", sourceURL: url))
    }

    @Test func `a single candidate is shown as the result`() async throws {
        let viewModel = try makeViewModel(resolver: FakeLinkResolver(.success(resolution(.needsConfirmation, [witcher]))))
        viewModel.link = url.absoluteString
        _ = await viewModel.resolve()
        guard case .result(let result) = viewModel.phase else { Issue.record("Expected a result"); return }
        #expect(result.confirmed == witcher)
    }

    @Test func `no match falls back to Search with the title and the link`() async throws {
        let viewModel = try makeViewModel(resolver: FakeLinkResolver(.success(resolution(.notFound, [], query: "Hollow Knight: Silksong"))))
        viewModel.link = url.absoluteString
        let fallback = await viewModel.resolve()
        #expect(fallback == LinkSearchFallback(query: "Hollow Knight: Silksong", sourceURL: url))
        #expect(viewModel.phase == .input)
    }

    @Test func `an error can be retried or reset`() async throws {
        let resolver = FakeLinkResolver(.failure(UserFacingError.offline))
        let viewModel = try makeViewModel(resolver: resolver)
        viewModel.link = url.absoluteString
        _ = await viewModel.resolve()
        #expect(viewModel.phase == .failed(.offline))
        _ = await viewModel.resolve()
        #expect(resolver.resolvedURLs == [url, url], "Retry resolves the same link")
        viewModel.reset()
        #expect(viewModel.phase == .input)
        #expect(viewModel.link.isEmpty)
    }

    @Test func `starts with the deep-linked url once`() async throws {
        let resolver = FakeLinkResolver(.success(resolution(.matched, [hades])))
        let viewModel = try makeViewModel(resolver: resolver, initialURL: url)
        #expect(viewModel.link == url.absoluteString)
        _ = await viewModel.start()
        _ = await viewModel.start()
        #expect(resolver.resolvedURLs == [url])
        #expect(viewModel.phase != .input)
    }

    @Test func `without a deep link start does nothing`() async throws {
        let resolver = FakeLinkResolver()
        let viewModel = try makeViewModel(resolver: resolver)
        #expect(await viewModel.start() == nil)
        #expect(resolver.resolvedURLs.isEmpty)
    }
}

@MainActor
struct SearchSourceTests {
    @Test func `quick add keeps a link from link import`() async throws {
        let library = try makeLibrary()
        let viewModel = SearchViewModelImpl(catalog: FakeCatalog(), library: library, preferences: InMemoryPreferencesRepository(), toasts: ToastCenter())
        let url = URL(string: "https://www.tiktok.com/@a/video/1")!
        #expect(await viewModel.quickAdd(PreviewFixtures.hades, sourceURL: url))
        #expect(try await library.entry(gameID: PreviewFixtures.hades.id)?.sourceURL == url)
        #expect(!(await viewModel.quickAdd(PreviewFixtures.hades, sourceURL: url)), "Already tracked")
    }

    @Test func `the router opens Search with the title and keeps the link`() {
        let router = AppRouter()
        router.homePath.append(AppRoute.addFromLink(url: nil))
        let url = URL(string: "https://youtu.be/x")!
        router.searchFallback(query: "Celeste", sourceURL: url)
        #expect(router.homePath.isEmpty, "Link import closes")
        #expect(router.selectedTab == .search)
        #expect(router.searchQuery == "Celeste")
        #expect(router.searchSourceURL == url)
    }

    @Test func `an add link replaces a link import that is showing`() async throws {
        let router = AppRouter()
        router.homePath.append(AppRoute.addFromLink(url: nil))
        let url = URL(string: "https://youtu.be/x")!
        router.open(.add(url: url))
        #expect(router.homePath.isEmpty, "Pops first")
        try await Task.sleep(for: .milliseconds(700))
        #expect(router.homePath == NavigationPath([AppRoute.addFromLink(url: url)]))
    }

    @Test func `an add link opens link import on Home`() {
        let router = AppRouter(selectedTab: .search)
        let url = URL(string: "https://youtu.be/x")!
        router.open(.add(url: url))
        #expect(router.selectedTab == .home)
        #expect(router.homePath == NavigationPath([AppRoute.addFromLink(url: url)]))
    }
}
