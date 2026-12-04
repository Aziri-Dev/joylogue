import Foundation

/// Filters and sort of a status collection (`status/[status].tsx`, `lib/backlog-filters.ts`).
nonisolated struct CollectionFilters: Equatable, Sendable {
    enum RatingFilter: String, CaseIterable, Identifiable, Sendable {
        case all, rated, notRated
        var id: Self { self }
        var label: LocalizedStringResource {
            switch self {
            case .all: "All games"
            case .rated: "Rated"
            case .notRated: "Not rated"
            }
        }
    }

    enum Sort: String, CaseIterable, Identifiable, Sendable {
        case recent, rating, title
        var id: Self { self }
        var label: LocalizedStringResource {
            switch self {
            case .recent: "Recently added"
            case .rating: "Highest rated"
            case .title: "Title"
            }
        }
    }

    var rating = RatingFilter.all
    /// `nil` means every source.
    var source: GameSourceKind?
    var sort = Sort.recent

    /// Whether a filter (not the sort) narrows the collection.
    var isFiltering: Bool { rating != .all || source != nil }

    /// Search (case- and diacritic-insensitive substring of the title), filters, then sort.
    /// Recent: newest first. Highest rated: unrated last, ties keep the recent order.
    /// Title: localized standard order.
    func apply(to entries: [BacklogEntry], query: String) -> [BacklogEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let recent = entries.sorted { $0.addedAt > $1.addedAt }
        let filtered = recent.filter { entry in
            if !trimmed.isEmpty, !entry.game.name.localizedStandardContains(trimmed) { return false }
            switch rating {
            case .all: break
            case .rated: if entry.rating == nil { return false }
            case .notRated: if entry.rating != nil { return false }
            }
            if let source, entry.sourceKind != source { return false }
            return true
        }
        switch sort {
        case .recent:
            return filtered
        case .rating:
            return filtered.enumerated()
                .sorted { lhs, rhs in
                    let left = lhs.element.rating?.value ?? -1
                    let right = rhs.element.rating?.value ?? -1
                    return left != right ? left > right : lhs.offset < rhs.offset
                }
                .map(\.element)
        case .title:
            return filtered.sorted { $0.game.name.localizedStandardCompare($1.game.name) == .orderedAscending }
        }
    }
}

/// Grid of covers or a shelf of game cases.
enum CollectionLayout: String, CaseIterable, Identifiable {
    case grid, shelf
    var id: Self { self }
    var label: LocalizedStringResource {
        switch self {
        case .grid: "Grid"
        case .shelf: "Shelf"
        }
    }
    var systemImage: String {
        switch self {
        case .grid: "square.grid.2x2"
        case .shelf: "books.vertical"
        }
    }
}
