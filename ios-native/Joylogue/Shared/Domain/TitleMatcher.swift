import Foundation

/// Ranks search results against detected titles: a port of `rankCandidates` and `hasExactTitle`
/// in `server/link-resolution.ts`. Score = exact normalized title × 2 + platform hint. Ties go to
/// the result matching an earlier (better) title, then to IGDB's order (the sort is stable).
nonisolated enum TitleMatcher {
    /// Case, width and diacritics folded, apostrophes dropped, every other non-alphanumeric run
    /// turned into one space: "Baldur’s Gate 3" and "BALDURS GATE 3" compare equal, and
    /// "Ghost of Yōtei" equals "Ghost of Yotei".
    static func comparable(_ value: String) -> String {
        let folded = value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .lowercased()
            .filter { !"'’`´".contains($0) }
        var result = ""
        var pendingSpace = false
        for character in folded {
            if character.isLetter || character.isNumber {
                if pendingSpace, !result.isEmpty { result.append(" ") }
                pendingSpace = false
                result.append(character)
            } else {
                pendingSpace = true
            }
        }
        return result
    }

    /// `games` best first.
    static func rank(_ games: [Game], titles: [String], platformHint: String?) -> [Game] {
        let comparableTitles = titles.map(comparable).filter { !$0.isEmpty }
        let hint = platformHint?.lowercased()
        return games.enumerated()
            .map { offset, game -> (game: Game, score: Int, titleIndex: Int, offset: Int) in
                let titleIndex = comparableTitles.firstIndex(of: comparable(game.name))
                let platformMatch = hint.map { hint in game.platforms.contains { $0.lowercased().contains(hint) } } ?? false
                let score = (titleIndex == nil ? 0 : 2) + (platformMatch ? 1 : 0)
                return (game, score, titleIndex ?? Int.max, offset)
            }
            .sorted { left, right in
                if left.score != right.score { return left.score > right.score }
                if left.titleIndex != right.titleIndex { return left.titleIndex < right.titleIndex }
                return left.offset < right.offset
            }
            .map(\.game)
    }

    /// Whether `game`'s name equals one of `titles` once normalized.
    static func isExactMatch(_ game: Game, titles: [String]) -> Bool {
        let name = comparable(game.name)
        return titles.contains { comparable($0) == name }
    }
}
