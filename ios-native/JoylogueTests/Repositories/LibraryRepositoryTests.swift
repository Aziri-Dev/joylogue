import Foundation
import SwiftData
import Testing
@testable import Joylogue

struct LibraryRepositoryTests {
    private let hades = Game(id: 113112, name: "Hades", platforms: ["PC"], genres: ["Indie"])

    private func makeRepository() -> SwiftDataLibraryRepository {
        SwiftDataLibraryRepository(modelContainer: ModelContainerFactory.makeInMemory())
    }

    @Test func `save creates an entry with defaults`() async throws {
        let library = makeRepository()
        let entry = try await library.save(hades, status: .wantToPlay, sourceURL: nil)
        #expect(entry.status == .wantToPlay)
        #expect(entry.progressCurrent == 0)
        #expect(entry.progressTotal == 100)
        #expect(entry.rating == nil)
        #expect(try await library.entries().map(\.gameID) == [113112])
        #expect(try await library.entry(gameID: 113112)?.game.name == "Hades")
    }

    @Test func `saving twice keeps one entry and applies the transition`() async throws {
        let library = makeRepository()
        let source = URL(string: "https://youtu.be/x")
        let first = try await library.save(hades, status: .playing, sourceURL: source)
        let started = try #require(first.startedAt)
        try await library.updateProgress(gameID: 113112, current: 30)
        let renamed = Game(id: 113112, name: "Hades (2020)")
        let second = try await library.save(renamed, status: .playing, sourceURL: nil)
        #expect(second.id == first.id)
        #expect(second.startedAt == started)
        #expect(second.progressCurrent == 30)
        #expect(second.sourceURL == source)
        #expect(second.game.name == "Hades (2020)")
        #expect(second.game.platforms == ["PC"])
        #expect(try await library.entries().count == 1)
    }

    @Test func `status updates follow StatusTransition`() async throws {
        let library = makeRepository()
        let before = Date.now
        try await library.save(hades, status: .wantToPlay, sourceURL: nil)
        let playing = try await library.updateStatus(gameID: 113112, to: .playing)
        let startedAt = try #require(playing.startedAt)
        #expect(startedAt >= before)
        try await library.updateProgress(gameID: 113112, current: 60)
        let completed = try await library.updateStatus(gameID: 113112, to: .completed)
        #expect(completed.progressCurrent == 100)
        let completedAt = try #require(completed.completedAt)
        let shelved = try await library.updateStatus(gameID: 113112, to: .shelved)
        #expect(shelved.startedAt == startedAt)
        #expect(shelved.completedAt == completedAt)
        #expect(shelved.progressCurrent == 100)
    }

    @Test func `progress is clamped and rating can be set and cleared`() async throws {
        let library = makeRepository()
        try await library.save(hades, status: .playing, sourceURL: nil)
        #expect(try await library.updateProgress(gameID: 113112, current: 140).progressCurrent == 100)
        #expect(try await library.updateRating(gameID: 113112, to: Rating(4.5)).rating == Rating(4.5))
        #expect(try await library.entry(gameID: 113112)?.rating?.value == 4.5)
        #expect(try await library.updateRating(gameID: 113112, to: nil).rating == nil)
    }

    @Test func `remove deletes the game and its item`() async throws {
        let container = ModelContainerFactory.makeInMemory()
        let library = SwiftDataLibraryRepository(modelContainer: container)
        try await library.save(hades, status: .completed, sourceURL: nil)
        try await library.remove(gameID: 113112)
        #expect(try await library.entries().isEmpty)
        let context = ModelContext(container)
        #expect(try context.fetchCount(FetchDescriptor<BacklogItemRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<GameRecord>()) == 0)
        try await library.remove(gameID: 113112)
    }

    @Test func `updating a missing game throws notInBacklog`() async {
        let library = makeRepository()
        await #expect(throws: LibraryError.notInBacklog(gameID: 7)) {
            try await library.updateStatus(gameID: 7, to: .playing)
        }
    }

    @Test func `entries are newest first`() async throws {
        let library = makeRepository()
        try await library.save(Game(id: 1, name: "Old"), status: .wantToPlay, sourceURL: nil)
        try await library.save(Game(id: 2, name: "New"), status: .wantToPlay, sourceURL: nil)
        #expect(try await library.entries().map(\.gameID) == [2, 1])
    }

    @Test func `writes are published as changes`() async throws {
        let library = makeRepository()
        let stream = library.changes()
        try await library.save(hades, status: .wantToPlay, sourceURL: nil)
        try await library.updateStatus(gameID: 113112, to: .playing)
        try await library.remove(gameID: 113112)
        var iterator = stream.makeAsyncIterator()
        #expect(await iterator.next() == .saved(gameID: 113112))
        #expect(await iterator.next() == .updated(gameID: 113112))
        #expect(await iterator.next() == .removed(gameID: 113112))
    }

    @Test func `seeding replaces the store with the demo backlog`() async throws {
        let container = ModelContainerFactory.makeInMemory()
        try ModelContainerFactory.seed([BacklogEntry(game: hades, status: .playing, addedAt: .now)], into: container)
        try ModelContainerFactory.seed(PreviewFixtures.demoBacklog(), into: container)
        let entries = try await SwiftDataLibraryRepository(modelContainer: container).entries()
        #expect(entries.count == 12)
        try ModelContainerFactory.seed([], into: container)
        #expect(try await SwiftDataLibraryRepository(modelContainer: container).entries().isEmpty)
    }

    @Test func `an unreadable store is recreated`() throws {
        let url = URL.temporaryDirectory.appending(path: "broken-\(UUID().uuidString).store")
        try Data("not a database".utf8).write(to: url)
        let container = ModelContainerFactory.make(.onDisk(url: url, reset: false))
        let context = ModelContext(container)
        #expect(try context.fetchCount(FetchDescriptor<GameRecord>()) == 0)
        ModelContainerFactory.deleteStore(at: url)
    }
}
