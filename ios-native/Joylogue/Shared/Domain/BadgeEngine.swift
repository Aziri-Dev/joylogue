import Foundation

/// Badge tiers (plan §1.3 #31). Single-milestone badges are `standard`.
nonisolated enum BadgeTier: String, Codable, CaseIterable, Comparable, Hashable, Sendable {
    case standard, bronze, silver, gold

    var label: LocalizedStringResource {
        switch self {
        case .standard: "Earned"
        case .bronze: "Bronze"
        case .silver: "Silver"
        case .gold: "Gold"
        }
    }

    /// Stars shown next to the tier (never color alone): 1, 2, 3; none for standard.
    var stars: Int {
        switch self {
        case .standard: 0
        case .bronze: 1
        case .silver: 2
        case .gold: 3
        }
    }

    static func < (lhs: BadgeTier, rhs: BadgeTier) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}

/// The ten badges of `lib/badges.ts`. "Passed It On" (a friend recommendation, cut with the
/// social features) became "Spread the Word": the first shared card.
nonisolated enum BadgeID: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
    case firstSave = "first-save"
    case pressStart = "press-start"
    case backlogBuilder = "backlog-builder"
    case rollCredits = "roll-credits"
    case critic
    case masterpiece
    case foundInTheWild = "found-in-the-wild"
    case hiddenGems = "hidden-gems"
    case spreadTheWord = "spread-the-word"
    case genreExplorer = "genre-explorer"

    var id: String { rawValue }
}

nonisolated enum BadgeMetric: Hashable, Sendable {
    case savedGames, startedGames, completedGames, ratedGames, fiveStarGames
    case linkedGames, socialGames, shares, completedGenres
}

nonisolated struct BadgeMilestone: Hashable, Sendable {
    let target: Int
    let tier: BadgeTier
}

nonisolated struct BadgeDefinition: Hashable, Sendable, Identifiable {
    let id: BadgeID
    let title: LocalizedStringResource
    let description: LocalizedStringResource
    let metric: BadgeMetric
    let milestones: [BadgeMilestone]
    let systemImage: String

    static func == (lhs: BadgeDefinition, rhs: BadgeDefinition) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// One earned tier of one badge. `key` ("first-save:standard") is what is stored.
nonisolated struct BadgeUnlock: Hashable, Sendable, Identifiable {
    let badge: BadgeID
    let tier: BadgeTier

    var key: String { "\(badge.rawValue):\(tier.rawValue)" }
    var id: String { key }
}

/// A badge's state for the gallery and detail screens.
nonisolated struct BadgeProgress: Hashable, Sendable, Identifiable {
    struct Milestone: Hashable, Sendable {
        let target: Int
        let tier: BadgeTier
        let unlockedAt: Date?
        var isUnlocked: Bool { unlockedAt != nil }
    }

    let definition: BadgeDefinition
    let current: Int
    let milestones: [Milestone]

    var id: BadgeID { definition.id }
    var nextMilestone: Milestone? { milestones.first { !$0.isUnlocked } }
    /// The best unlocked tier, or `nil` while locked.
    var highestTier: BadgeTier? { milestones.last(where: \.isUnlocked)?.tier }
    var isUnlocked: Bool { highestTier != nil }
    /// Toward the next milestone (1 when every tier is earned).
    var fraction: Double {
        let target = nextMilestone?.target ?? milestones.last?.target ?? 1
        return min(1, Double(current) / Double(max(target, 1)))
    }
}

/// Port of `lib/badges.ts`: counts the backlog into a snapshot, lists eligible unlocks and
/// builds progress. Unlocks are never revoked: removing games lowers the counts, but stored
/// unlock dates stay (the caller only ever adds keys).
nonisolated enum BadgeEngine {
    private static func standard(_ target: Int) -> [BadgeMilestone] { [BadgeMilestone(target: target, tier: .standard)] }
    private static func progressive(_ bronze: Int, _ silver: Int, _ gold: Int) -> [BadgeMilestone] {
        [BadgeMilestone(target: bronze, tier: .bronze), BadgeMilestone(target: silver, tier: .silver), BadgeMilestone(target: gold, tier: .gold)]
    }

    static let definitions: [BadgeDefinition] = [
        BadgeDefinition(id: .firstSave, title: "First Save", description: "Save your first game.", metric: .savedGames, milestones: standard(1), systemImage: "bookmark.fill"),
        BadgeDefinition(id: .pressStart, title: "Press Start", description: "Start playing a game from your backlog.", metric: .startedGames, milestones: standard(1), systemImage: "play.fill"),
        BadgeDefinition(id: .backlogBuilder, title: "Backlog Builder", description: "Build a backlog worth coming back to.", metric: .savedGames, milestones: progressive(5, 25, 100), systemImage: "gamecontroller.fill"),
        BadgeDefinition(id: .rollCredits, title: "Roll Credits", description: "Finish games and roll the credits.", metric: .completedGames, milestones: progressive(1, 10, 50), systemImage: "checkmark.seal.fill"),
        BadgeDefinition(id: .critic, title: "Critic", description: "Rate the games you have played.", metric: .ratedGames, milestones: progressive(5, 25, 100), systemImage: "star.fill"),
        BadgeDefinition(id: .masterpiece, title: "Masterpiece", description: "Give a game a five-star rating.", metric: .fiveStarGames, milestones: standard(1), systemImage: "sparkles"),
        BadgeDefinition(id: .foundInTheWild, title: "Found in the Wild", description: "Save a game from a link someone shared.", metric: .linkedGames, milestones: standard(1), systemImage: "link"),
        BadgeDefinition(id: .hiddenGems, title: "Hidden Gems", description: "Save 10 games from YouTube, TikTok, or Instagram links.", metric: .socialGames, milestones: standard(10), systemImage: "diamond.fill"),
        BadgeDefinition(id: .spreadTheWord, title: "Spread the Word", description: "Share a game or list card for the first time.", metric: .shares, milestones: standard(1), systemImage: "paperplane.fill"),
        BadgeDefinition(id: .genreExplorer, title: "Genre Explorer", description: "Complete games across different genres.", metric: .completedGenres, milestones: progressive(3, 6, 10), systemImage: "dice.fill"),
    ]

    static func definition(_ id: BadgeID) -> BadgeDefinition {
        definitions.first { $0.id == id }!
    }

    /// Counts per metric (`createBadgeSnapshot`).
    static func snapshot(entries: [BacklogEntry], shareCount: Int) -> [BadgeMetric: Int] {
        var genres = Set<String>()
        var counts: [BadgeMetric: Int] = [.savedGames: entries.count, .shares: shareCount]
        for entry in entries {
            if entry.startedAt != nil { counts[.startedGames, default: 0] += 1 }
            if entry.rating != nil { counts[.ratedGames, default: 0] += 1 }
            if entry.rating?.value == 5 { counts[.fiveStarGames, default: 0] += 1 }
            if entry.sourceURL != nil {
                counts[.linkedGames, default: 0] += 1
                if [.youtube, .tiktok, .instagram].contains(entry.sourceKind) { counts[.socialGames, default: 0] += 1 }
            }
            if entry.completedAt != nil {
                counts[.completedGames, default: 0] += 1
                for genre in entry.game.genres {
                    let normalized = genre.trimmingCharacters(in: .whitespaces).lowercased()
                    if !normalized.isEmpty { genres.insert(normalized) }
                }
            }
        }
        counts[.completedGenres] = genres.count
        return counts
    }

    /// Every tier the snapshot qualifies for (`getEligibleBadgeUnlocks`).
    static func eligibleUnlocks(_ snapshot: [BadgeMetric: Int]) -> [BadgeUnlock] {
        definitions.flatMap { badge in
            badge.milestones
                .filter { snapshot[badge.metric, default: 0] >= $0.target }
                .map { BadgeUnlock(badge: badge.id, tier: $0.tier) }
        }
    }

    /// Eligible tiers that aren't stored yet, in definition order.
    static func newUnlocks(_ snapshot: [BadgeMetric: Int], existing: Set<String>) -> [BadgeUnlock] {
        eligibleUnlocks(snapshot).filter { !existing.contains($0.key) }
    }

    /// Progress for every badge (`getBadgeProgress`). Stored unlocks count even when the
    /// counts have since dropped.
    static func progress(_ snapshot: [BadgeMetric: Int], unlockDates: [String: Date]) -> [BadgeProgress] {
        definitions.map { badge in
            BadgeProgress(
                definition: badge,
                current: snapshot[badge.metric, default: 0],
                milestones: badge.milestones.map { milestone in
                    BadgeProgress.Milestone(
                        target: milestone.target,
                        tier: milestone.tier,
                        unlockedAt: unlockDates[BadgeUnlock(badge: badge.id, tier: milestone.tier).key]
                    )
                }
            )
        }
    }
}
