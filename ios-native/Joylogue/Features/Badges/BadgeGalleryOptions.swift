import Foundation

/// The gallery's Status filter (`app/(badges)/badges.tsx`): all, earned or not yet earned.
enum BadgeGalleryFilter: String, CaseIterable, Identifiable {
    case all, earned, locked

    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .all: "All badges"
        case .earned: "Earned"
        case .locked: "Not yet earned"
        }
    }

    func includes(_ badge: BadgeProgress) -> Bool {
        switch self {
        case .all: true
        case .earned: badge.isUnlocked
        case .locked: !badge.isUnlocked
        }
    }
}

/// The gallery's sort: the badge path (definition order), closest to the next tier, or title.
enum BadgeGallerySort: String, CaseIterable, Identifiable {
    case path, progress, title

    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .path: "Badge path"
        case .progress: "Closest to earning"
        case .title: "Title"
        }
    }

    /// Stable: ties keep the badge path's order.
    func sorted(_ badges: [BadgeProgress]) -> [BadgeProgress] {
        switch self {
        case .path:
            return badges
        case .progress:
            return badges.enumerated()
                .sorted { $0.element.fraction != $1.element.fraction ? $0.element.fraction > $1.element.fraction : $0.offset < $1.offset }
                .map(\.element)
        case .title:
            return badges.enumerated()
                .sorted {
                    let order = String(localized: $0.element.definition.title).localizedStandardCompare(String(localized: $1.element.definition.title))
                    return order == .orderedSame ? $0.offset < $1.offset : order == .orderedAscending
                }
                .map(\.element)
        }
    }
}
