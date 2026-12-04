import Foundation

/// A want-to-play game short enough to finish soon.
nonisolated struct QuickWin: Identifiable, Hashable, Sendable {
    let game: Game
    /// Main story length rounded to half hours.
    let mainStoryHours: Double

    var id: Int { game.id }
}

/// Quick wins (plan §1.2 #20, `hooks/use-quick-win-games.ts`), as pure functions.
///
/// - Candidates: want-to-play games in Tonight's Pick order (platform-ranked, ties stable), at most 20.
/// - A game qualifies when its main story is known and, rounded to 0.5 h, is at most 12 h.
/// - Shortest first; equal lengths keep the candidate order.
nonisolated enum QuickWinsEngine {
    static let maximumHours = 12.0
    /// How many games are sent to `/playtimes` (the proxy accepts up to 20 ids).
    static let maximumCandidates = 20
    /// The Home rail shows this many.
    static let railLimit = 12

    static func candidates(from entries: [BacklogEntry], preferences: [PlatformPreference]) -> [BacklogEntry] {
        Array(TonightsPickEngine.candidates(from: entries, preferences: preferences).prefix(maximumCandidates))
    }

    /// `seconds / 3600`, rounded to the nearest half hour (halves round up, like `Math.round`).
    static func roundedHours(seconds: Int64) -> Double {
        (Double(seconds) / 3_600 * 2).rounded(.toNearestOrAwayFromZero) / 2
    }

    static func quickWins(
        candidates: [BacklogEntry],
        playtimes: [Int: GameDetail.Playtime],
        limit: Int = railLimit
    ) -> [QuickWin] {
        let wins = candidates.enumerated().compactMap { offset, entry -> (offset: Int, win: QuickWin)? in
            guard let seconds = playtimes[entry.gameID]?.mainStory?.components.seconds, seconds > 0 else { return nil }
            let hours = roundedHours(seconds: seconds)
            guard hours <= maximumHours else { return nil }
            return (offset, QuickWin(game: entry.game, mainStoryHours: hours))
        }
        return wins
            .sorted { $0.win.mainStoryHours != $1.win.mainStoryHours ? $0.win.mainStoryHours < $1.win.mainStoryHours : $0.offset < $1.offset }
            .prefix(limit)
            .map(\.win)
    }
}
