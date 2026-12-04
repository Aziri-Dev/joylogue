import Foundation

/// A want-to-play game saved a while ago.
nonisolated struct ForgottenSave: Identifiable, Hashable, Sendable {
    let entry: BacklogEntry
    /// Whole weeks since it was saved.
    let weeksAgo: Int

    var id: Int { entry.gameID }
}

/// "Still on your wishlist" (plan §1.2 #19, `components/forgotten-saves.tsx`), as pure functions.
///
/// - Want-to-play games saved at least 14 days before `now`, oldest first (ties by game id).
/// - The list is rotated by the day number since 1970 (UTC), so a different game leads each day.
/// - Three are shown.
nonisolated enum ForgottenSavesEngine {
    static let threshold: TimeInterval = 14 * 86_400
    static let shownCount = 3

    static func saves(from entries: [BacklogEntry], now: Date) -> [ForgottenSave] {
        let candidates = entries
            .filter { $0.status == .wantToPlay && now.timeIntervalSince($0.addedAt) >= threshold }
            .sorted { $0.addedAt != $1.addedAt ? $0.addedAt < $1.addedAt : $0.gameID < $1.gameID }
        guard !candidates.isEmpty else { return [] }
        let start = dayNumber(now) % candidates.count
        let rotated = candidates[start...] + candidates[..<start]
        return rotated.prefix(shownCount).map { entry in
            ForgottenSave(entry: entry, weeksAgo: Int(now.timeIntervalSince(entry.addedAt) / (7 * 86_400)))
        }
    }

    /// Whole days since 1970-01-01 UTC.
    static func dayNumber(_ date: Date) -> Int {
        Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
    }
}
