import Foundation
import Testing
@testable import Joylogue

/// A backlog entry for engine tests: `daysAgo` days before `now`.
private func entry(
    _ id: Int,
    _ status: BacklogStatus = .wantToPlay,
    daysAgo: Double,
    platforms: [String] = ["PC (Microsoft Windows)"],
    now: Date
) -> BacklogEntry {
    BacklogEntry(
        game: Game(id: id, name: "Game \(id)", platforms: platforms),
        status: status,
        addedAt: now.addingTimeInterval(-daysAgo * 86_400)
    )
}

private let now = Date(timeIntervalSince1970: 1_796_342_400) // 2026-12-04 00:00 UTC

struct TonightsPickEngineTests {
    @Test func `candidates are want-to-play, newest first`() {
        let entries = [
            entry(1, daysAgo: 9, now: now),
            entry(2, .playing, daysAgo: 1, now: now),
            entry(3, daysAgo: 2, now: now),
            entry(4, .completed, daysAgo: 3, now: now),
            entry(5, daysAgo: 6, now: now),
        ]
        #expect(TonightsPickEngine.candidates(from: entries, preferences: []).map(\.gameID) == [3, 5, 1])
    }

    @Test func `platform ranking keeps ties in their order`() {
        let entries = [
            entry(1, daysAgo: 1, platforms: ["PC (Microsoft Windows)"], now: now),
            entry(2, daysAgo: 2, platforms: ["PlayStation 5"], now: now),
            entry(3, daysAgo: 3, platforms: ["PC (Microsoft Windows)"], now: now),
            entry(4, daysAgo: 4, platforms: ["PlayStation 5", "PC (Microsoft Windows)"], now: now),
            entry(5, daysAgo: 5, platforms: ["PlayStation 4"], now: now),
        ]
        let ranked = TonightsPickEngine.candidates(from: entries, preferences: [.playstation, .pc])
        #expect(ranked.map(\.gameID) == [4, 1, 2, 3, 5])
        let playstation = TonightsPickEngine.candidates(from: entries, preferences: [.playstation])
        #expect(playstation.map(\.gameID) == [2, 4, 5, 1, 3])
    }

    @Test func `equal dates fall back to the game id`() {
        let entries = [entry(9, daysAgo: 1, now: now), entry(3, daysAgo: 1, now: now)]
        #expect(TonightsPickEngine.candidates(from: entries, preferences: []).map(\.gameID) == [3, 9])
    }

    @Test func `the stored pick survives while it is a candidate`() {
        let candidates = [entry(1, daysAgo: 1, now: now), entry(2, daysAgo: 2, now: now)]
        #expect(TonightsPickEngine.resolve(storedID: 2, in: candidates) == 2)
        #expect(TonightsPickEngine.resolve(storedID: 7, in: candidates) == 1)
        #expect(TonightsPickEngine.resolve(storedID: nil, in: candidates) == 1)
        #expect(TonightsPickEngine.resolve(storedID: 1, in: []) == nil)
    }

    @Test func `shuffle cycles in a fixed order and wraps around`() {
        let candidates = (1...3).map { entry($0, daysAgo: Double($0), now: now) }
        var pick: Int? = 1
        var seen: [Int] = []
        for _ in 0..<4 {
            pick = TonightsPickEngine.shuffle(from: pick, in: candidates)
            seen.append(pick ?? -1)
        }
        #expect(seen == [2, 3, 1, 2])
        #expect(TonightsPickEngine.shuffle(from: 99, in: candidates) == 1)
        #expect(TonightsPickEngine.shuffle(from: 1, in: [candidates[0]]) == nil)
    }

    @Test func `start playing moves on to the first remaining candidate`() {
        let candidates = (1...3).map { entry($0, daysAgo: Double($0), now: now) }
        #expect(TonightsPickEngine.next(afterStarting: 2, in: candidates) == 1)
        #expect(TonightsPickEngine.next(afterStarting: 1, in: candidates) == 2)
        #expect(TonightsPickEngine.next(afterStarting: 1, in: [candidates[0]]) == nil)
    }

    @Test(arguments: [
        (nil, nil), (0, nil), (600, 1), (5_400, 2), (139_240, 39),
    ] as [(Int64?, Int?)])
    func `approximate hours`(seconds: Int64?, hours: Int?) {
        #expect(TonightsPickEngine.approximateHours(seconds.map { .seconds($0) }) == hours)
    }
}

struct QuickWinsEngineTests {
    private func playtime(_ seconds: Int64?) -> GameDetail.Playtime {
        GameDetail.Playtime(mainStory: seconds.map { .seconds($0) }, mainPlusExtras: nil, completionist: nil, submissions: 3)
    }

    @Test(arguments: [
        (3_600, 1.0), (5_399, 1.5), (4_499, 1.0), (4_500, 1.5), (43_200, 12.0), (44_999, 12.5), (900, 0.5), (899, 0.0),
    ] as [(Int64, Double)])
    func `rounds to half hours`(seconds: Int64, hours: Double) {
        #expect(QuickWinsEngine.roundedHours(seconds: seconds) == hours)
    }

    @Test func `keeps games up to 12 hours, shortest first`() {
        let candidates = (1...6).map { entry($0, daysAgo: Double($0), now: now) }
        let playtimes: [Int: GameDetail.Playtime] = [
            1: playtime(36_000),   // 10 h
            2: playtime(44_000),   // 12 h after rounding → kept
            3: playtime(45_000),   // 12.5 h → dropped
            4: playtime(7_200),    // 2 h
            5: playtime(nil),      // unknown → dropped
            // 6 has no playtime at all → dropped
        ]
        let wins = QuickWinsEngine.quickWins(candidates: candidates, playtimes: playtimes)
        #expect(wins.map(\.game.id) == [4, 1, 2])
        #expect(wins.map(\.mainStoryHours) == [2, 10, 12])
    }

    @Test func `equal lengths keep the candidate order`() {
        let candidates = [entry(5, daysAgo: 1, now: now), entry(2, daysAgo: 2, now: now), entry(8, daysAgo: 3, now: now)]
        let playtimes = [5: playtime(7_000), 2: playtime(7_400), 8: playtime(3_600)]
        #expect(QuickWinsEngine.quickWins(candidates: candidates, playtimes: playtimes).map(\.game.id) == [8, 5, 2])
    }

    @Test func `candidates are capped at twenty and limited on output`() {
        let entries = (1...25).map { entry($0, daysAgo: Double($0), now: now) }
        let candidates = QuickWinsEngine.candidates(from: entries, preferences: [])
        #expect(candidates.count == 20)
        let playtimes = Dictionary(uniqueKeysWithValues: candidates.map { ($0.gameID, playtime(3_600)) })
        #expect(QuickWinsEngine.quickWins(candidates: candidates, playtimes: playtimes).count == QuickWinsEngine.railLimit)
        #expect(QuickWinsEngine.quickWins(candidates: candidates, playtimes: playtimes, limit: 20).count == 20)
    }
}

struct ForgottenSavesEngineTests {
    @Test func `only want-to-play saves of at least 14 days, oldest first`() {
        let entries = [
            entry(1, daysAgo: 13.99, now: now),
            entry(2, daysAgo: 14, now: now),
            entry(3, .playing, daysAgo: 40, now: now),
            entry(4, daysAgo: 30, now: now),
        ]
        let day = ForgottenSavesEngine.dayNumber(now)
        let saves = ForgottenSavesEngine.saves(from: entries, now: now)
        #expect(Set(saves.map(\.id)) == [2, 4])
        let oldestFirst = [4, 2]
        let start = day % 2
        #expect(saves.map(\.id) == Array(oldestFirst[start...] + oldestFirst[..<start]))
    }

    @Test func `rotates daily and shows three`() {
        let entries = (1...5).map { entry($0, daysAgo: Double(14 + $0), now: now) }
        // Oldest first: 5, 4, 3, 2, 1.
        let oldestFirst = [5, 4, 3, 2, 1]
        let day = ForgottenSavesEngine.dayNumber(now)
        for offset in 0..<5 {
            let date = now.addingTimeInterval(Double(offset) * 86_400)
            // Moving `now` also ages every entry, but none crosses the threshold, so only the
            // rotation changes.
            let start = (day + offset) % 5
            let expected = Array((oldestFirst[start...] + oldestFirst[..<start]).prefix(3))
            #expect(ForgottenSavesEngine.saves(from: entries, now: date).map(\.id) == expected)
        }
    }

    @Test func `the same day always gives the same selection`() {
        let entries = (1...5).map { entry($0, daysAgo: Double(14 + $0), now: now) }
        let morning = ForgottenSavesEngine.saves(from: entries, now: now.addingTimeInterval(3_600))
        let evening = ForgottenSavesEngine.saves(from: entries, now: now.addingTimeInterval(80_000))
        #expect(morning.map(\.id) == evening.map(\.id))
    }

    @Test func `weeks are whole weeks`() {
        let saves = ForgottenSavesEngine.saves(from: [entry(1, daysAgo: 20, now: now)], now: now)
        #expect(saves.first?.weeksAgo == 2)
        #expect(ForgottenSavesEngine.saves(from: [], now: now).isEmpty)
    }
}
