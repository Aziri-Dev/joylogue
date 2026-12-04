import Foundation

/// The Search toolbar filters (`app/(tabs)/(search)/index.tsx`): backlog, release and sort.
nonisolated struct SearchFilters: Equatable, Sendable {
    enum Backlog: String, CaseIterable, Identifiable, Sendable {
        case all, notTracked, tracked
        var id: Self { self }
        var label: LocalizedStringResource {
            switch self {
            case .all: "All games"
            case .notTracked: "Not tracked"
            case .tracked: "Already tracked"
            }
        }
    }

    enum Release: String, CaseIterable, Identifiable, Sendable {
        case any, released, upcoming
        var id: Self { self }
        var label: LocalizedStringResource {
            switch self {
            case .any: "Any release"
            case .released: "Released"
            case .upcoming: "Upcoming or TBA"
            }
        }
    }

    enum Sort: String, CaseIterable, Identifiable, Sendable {
        case relevance, newest, oldest
        var id: Self { self }
        var label: LocalizedStringResource {
            switch self {
            case .relevance: "Relevance"
            case .newest: "Newest first"
            case .oldest: "Oldest first"
            }
        }
    }

    var backlog = Backlog.all
    var release = Release.any
    var sort = Sort.relevance

    var isActive: Bool { self != SearchFilters() }

    /// Filters and sorts `games` (already de-duplicated and ranked). Released means a known date
    /// on or before `now`; unknown dates count as upcoming/TBA. Newest puts unknown dates last,
    /// oldest puts them first (Expo compared strings with `""` for null).
    func apply(to games: [Game], trackedIDs: Set<Int>, now: Date) -> [Game] {
        let filtered = games.filter { game in
            switch backlog {
            case .all: break
            case .tracked: guard trackedIDs.contains(game.id) else { return false }
            case .notTracked: guard !trackedIDs.contains(game.id) else { return false }
            }
            switch release {
            case .any: return true
            case .released: return game.releaseDate.map { $0 <= now } ?? false
            case .upcoming: return game.releaseDate.map { $0 > now } ?? true
            }
        }
        switch sort {
        case .relevance:
            return filtered
        case .newest:
            return stableSorted(filtered) { ($0.releaseDate ?? .distantPast) > ($1.releaseDate ?? .distantPast) }
        case .oldest:
            return stableSorted(filtered) { ($0.releaseDate ?? .distantPast) < ($1.releaseDate ?? .distantPast) }
        }
    }

    private func stableSorted(_ games: [Game], by areInOrder: (Game, Game) -> Bool) -> [Game] {
        games.enumerated()
            .sorted { lhs, rhs in
                if areInOrder(lhs.element, rhs.element) { return true }
                if areInOrder(rhs.element, lhs.element) { return false }
                return lhs.offset < rhs.offset
            }
            .map(\.element)
    }
}
