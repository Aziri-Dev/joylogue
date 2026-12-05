import Foundation
import Testing
@testable import Joylogue

struct BadgeEngineTests {
    private func tiers(_ badge: BadgeID, _ metric: BadgeMetric, _ count: Int) -> [BadgeTier] {
        BadgeEngine.eligibleUnlocks([metric: count]).filter { $0.badge == badge }.map(\.tier)
    }

    @Test(arguments: [
        (0, []), (4, []), (5, [.bronze]), (24, [.bronze]), (25, [.bronze, .silver]),
        (99, [.bronze, .silver]), (100, [.bronze, .silver, .gold]), (500, [.bronze, .silver, .gold]),
    ] as [(Int, [BadgeTier])])
    func `backlog builder tiers at 5, 25 and 100 saves`(count: Int, expected: [BadgeTier]) {
        #expect(tiers(.backlogBuilder, .savedGames, count) == expected)
    }

    @Test(arguments: [(0, []), (1, [.bronze]), (9, [.bronze]), (10, [.bronze, .silver]), (49, [.bronze, .silver]), (50, [.bronze, .silver, .gold])] as [(Int, [BadgeTier])])
    func `roll credits tiers at 1, 10 and 50 completions`(count: Int, expected: [BadgeTier]) {
        #expect(tiers(.rollCredits, .completedGames, count) == expected)
    }

    @Test(arguments: [(2, []), (3, [.bronze]), (5, [.bronze]), (6, [.bronze, .silver]), (9, [.bronze, .silver]), (10, [.bronze, .silver, .gold])] as [(Int, [BadgeTier])])
    func `genre explorer tiers at 3, 6 and 10 genres`(count: Int, expected: [BadgeTier]) {
        #expect(tiers(.genreExplorer, .completedGenres, count) == expected)
    }

    @Test func `standard badges unlock at their single target`() {
        #expect(tiers(.firstSave, .savedGames, 1) == [.standard])
        #expect(tiers(.hiddenGems, .socialGames, 9).isEmpty)
        #expect(tiers(.hiddenGems, .socialGames, 10) == [.standard])
        #expect(tiers(.spreadTheWord, .shares, 0).isEmpty)
        #expect(tiers(.spreadTheWord, .shares, 1) == [.standard])
    }

    @Test func `there are ten badges and Passed It On became Spread the Word`() {
        #expect(BadgeEngine.definitions.count == 10)
        #expect(Set(BadgeEngine.definitions.map(\.id)) == Set(BadgeID.allCases))
        #expect(BadgeEngine.definition(.spreadTheWord).metric == .shares)
    }

    @Test func `the snapshot counts the backlog`() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let entries = [
            BacklogEntry(game: Game(id: 1, name: "A", genres: ["RPG", " rpg "]), status: .completed, rating: Rating(5),
                         sourceURL: URL(string: "https://youtu.be/x"), addedAt: now, startedAt: now, completedAt: now),
            BacklogEntry(game: Game(id: 2, name: "B", genres: ["Shooter"]), status: .completed, rating: Rating(3),
                         sourceURL: URL(string: "https://store.steampowered.com/app/1"), addedAt: now, startedAt: now, completedAt: now),
            BacklogEntry(game: Game(id: 3, name: "C", genres: ["Puzzle"]), status: .playing, addedAt: now, startedAt: now),
            BacklogEntry(game: Game(id: 4, name: "D"), status: .wantToPlay, addedAt: now),
        ]
        let snapshot = BadgeEngine.snapshot(entries: entries, shareCount: 2)
        #expect(snapshot[.savedGames] == 4)
        #expect(snapshot[.startedGames] == 3)
        #expect(snapshot[.completedGames] == 2)
        #expect(snapshot[.ratedGames] == 2)
        #expect(snapshot[.fiveStarGames] == 1)
        #expect(snapshot[.linkedGames] == 2)
        #expect(snapshot[.socialGames] == 1, "A store link isn't social")
        #expect(snapshot[.completedGenres] == 2, "Genres of completed games, case-insensitive")
        #expect(snapshot[.shares] == 2)
    }

    @Test func `progress keeps stored unlocks when counts drop`() throws {
        let key = BadgeUnlock(badge: .backlogBuilder, tier: .bronze).key
        let progress = try #require(BadgeEngine.progress([.savedGames: 2], unlockDates: [key: .now]).first { $0.id == .backlogBuilder })
        #expect(progress.highestTier == .bronze, "Never revoked")
        #expect(progress.nextMilestone?.tier == .silver)
        #expect(progress.fraction == 2.0 / 25.0)
        #expect(BadgeEngine.newUnlocks([.savedGames: 5], existing: [key]).allSatisfy { $0.badge != .backlogBuilder })
    }
}

@MainActor
struct BadgeCenterTests {
    private let hades = PreviewFixtures.hades

    @Test func `the first evaluation stores silently, later unlocks are revealed`() async throws {
        let library = try makeLibrary(PreviewFixtures.demoBacklog())
        let preferences = InMemoryPreferencesRepository()
        let center = BadgeCenter(library: library, preferences: preferences)
        await center.evaluate()
        #expect(preferences.badgeUnlocks[BadgeUnlock(badge: .firstSave, tier: .standard).key] != nil)
        #expect(center.reveal == nil, "No reveal for what the backlog already earned")

        center.recordShare()
        #expect(preferences.shareCount == 1)
        await center.evaluate()
        #expect(center.reveal == BadgeUnlock(badge: .spreadTheWord, tier: .standard))
        center.dismissReveal(BadgeUnlock(badge: .firstSave, tier: .standard))
        #expect(center.reveal != nil, "Closing another reveal does nothing")
        center.dismissReveal(BadgeUnlock(badge: .spreadTheWord, tier: .standard))
        #expect(center.reveal == nil)
    }

    @Test func `queues several unlocks and never revokes them`() async throws {
        let library = try makeLibrary()
        let preferences = InMemoryPreferencesRepository()
        let center = BadgeCenter(library: library, preferences: preferences)
        await center.evaluate()
        try await library.save(hades, status: .playing, sourceURL: URL(string: "https://youtu.be/x"))
        await center.evaluate()
        #expect(center.reveal?.badge == .firstSave)
        center.dismissReveal(BadgeUnlock(badge: .firstSave, tier: .standard))
        #expect(center.reveal?.badge == .pressStart)
        center.dismissReveal(BadgeUnlock(badge: .pressStart, tier: .standard))
        #expect(center.reveal?.badge == .foundInTheWild)

        try await library.remove(gameID: hades.id)
        await center.evaluate()
        #expect(preferences.badgeUnlocks.keys.contains(BadgeUnlock(badge: .firstSave, tier: .standard).key), "Kept after removal")
    }

    @Test func `reveals can be turned off (UI tests)`() async throws {
        let library = try makeLibrary()
        let preferences = InMemoryPreferencesRepository()
        let center = BadgeCenter(library: library, preferences: preferences, revealsEnabled: false)
        await center.evaluate()
        try await library.save(hades, status: .wantToPlay, sourceURL: nil)
        await center.evaluate()
        #expect(center.reveal == nil)
        #expect(preferences.badgeUnlocks.count == 1, "Still stored")
    }

    @Test func `a failed read skips the round without throwing`() async throws {
        let preferences = InMemoryPreferencesRepository()
        let center = BadgeCenter(library: FailingLibrary(), preferences: preferences)
        await center.evaluate()
        #expect(preferences.badgeUnlocks.isEmpty)
    }

    @Test func `gallery and detail view models load progress`() async throws {
        let library = try makeLibrary(PreviewFixtures.demoBacklog())
        let center = BadgeCenter(library: library, preferences: InMemoryPreferencesRepository())
        await center.evaluate()
        let gallery = BadgesViewModelImpl(center: center, library: library)
        await gallery.load()
        #expect(gallery.state.value?.count == 10)
        #expect(gallery.earnedCount > 0)

        let detail = BadgeDetailViewModelImpl(badge: .firstSave, center: center)
        await detail.load()
        #expect(detail.state.value?.highestTier == .standard)

        let failing = BadgesViewModelImpl(center: BadgeCenter(library: FailingLibrary(), preferences: InMemoryPreferencesRepository()), library: FailingLibrary())
        await failing.load()
        #expect(failing.state == .failed(.server))
    }
}

/// A library whose reads fail.
nonisolated struct FailingLibrary: LibraryRepository {
    func entries() async throws -> [BacklogEntry] { throw LibraryError.storage }
    func entry(gameID: Int) async throws -> BacklogEntry? { throw LibraryError.storage }
    func save(_ game: Game, status: BacklogStatus, sourceURL: URL?) async throws -> BacklogEntry { throw LibraryError.storage }
    func remove(gameID: Int) async throws { throw LibraryError.storage }
    func updateStatus(gameID: Int, to status: BacklogStatus) async throws -> BacklogEntry { throw LibraryError.storage }
    func updateProgress(gameID: Int, current: Int) async throws -> BacklogEntry { throw LibraryError.storage }
    func updateRating(gameID: Int, to rating: Rating?) async throws -> BacklogEntry { throw LibraryError.storage }
    func replaceAll(with entries: [BacklogEntry]) async throws { throw LibraryError.storage }
    func changes() -> AsyncStream<LibraryChange> { AsyncStream { $0.finish() } }
}
