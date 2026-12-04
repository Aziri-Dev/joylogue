import Foundation

/// Tonight's Pick (plan §1.2 #15, `app/(tabs)/(home)/index.tsx`), as pure functions.
///
/// - Candidates are the want-to-play games, most recently added first, then ranked by the
///   preferred platforms. Ranking is stable: games with the same score keep their order.
/// - The pick is persisted (`PreferencesRepository.tonightPickGameID`). A stored pick that is no
///   longer a candidate falls back to the first candidate.
/// - Shuffle moves to the next candidate in this fixed order and wraps around (free; Pro-only in Expo).
/// - Start playing removes the pick from the candidates and moves on to the first one left.
nonisolated enum TonightsPickEngine {
    /// Want-to-play entries in pick order.
    static func candidates(from entries: [BacklogEntry], preferences: [PlatformPreference]) -> [BacklogEntry] {
        let wantToPlay = entries
            .filter { $0.status == .wantToPlay }
            .sorted { $0.addedAt != $1.addedAt ? $0.addedAt > $1.addedAt : $0.gameID < $1.gameID }
        return PlatformPreference.rank(wantToPlay, by: preferences) { $0.game.platforms }
    }

    /// The stored pick when it is still a candidate, otherwise the first candidate.
    static func resolve(storedID: Int?, in candidates: [BacklogEntry]) -> Int? {
        if let storedID, candidates.contains(where: { $0.gameID == storedID }) { return storedID }
        return candidates.first?.gameID
    }

    /// The candidate after `currentID`, wrapping to the first. `nil` with fewer than two candidates
    /// (nothing to shuffle to).
    static func shuffle(from currentID: Int?, in candidates: [BacklogEntry]) -> Int? {
        guard candidates.count > 1 else { return nil }
        let index = candidates.firstIndex { $0.gameID == currentID } ?? -1
        return candidates[(index + 1) % candidates.count].gameID
    }

    /// The pick after `startedID` moved to Playing: the first candidate left, or `nil`.
    static func next(afterStarting startedID: Int, in candidates: [BacklogEntry]) -> Int? {
        candidates.first { $0.gameID != startedID }?.gameID
    }

    /// "~N h" for a main-story length: whole hours, at least 1 (Expo `Math.max(1, Math.round(…))`).
    static func approximateHours(_ mainStory: Duration?) -> Int? {
        guard let seconds = mainStory?.components.seconds, seconds > 0 else { return nil }
        return max(1, Int((Double(seconds) / 3_600).rounded()))
    }
}
