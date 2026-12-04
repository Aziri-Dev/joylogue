import Foundation
import SwiftUI

/// The "See all" feeds behind Home rails (`lib/home-feed.ts`, without the social feed).
enum HomeFeed: String, Hashable, CaseIterable, Identifiable {
    case upcoming
    case quickWins = "quick-wins"

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .upcoming: "Coming Soon"
        case .quickWins: "Quick wins"
        }
    }

    var subtitle: LocalizedStringResource {
        switch self {
        case .upcoming: "Games worth keeping on your radar"
        case .quickWins: "Games you could finish this weekend"
        }
    }

    var searchPrompt: LocalizedStringResource {
        switch self {
        case .upcoming: "Search upcoming games"
        case .quickWins: "Search quick wins"
        }
    }

    var seeAllLabel: LocalizedStringResource { "See all \(String(localized: title))" }
}

/// Caption lines shared by the Home rails and the feeds.
enum HomeCaption {
    /// "Dec 8 · PC" (the year only when it isn't this year; "Date TBA" without a date).
    static func upcoming(_ game: Game, now: Date = .now) -> Text {
        let date = releaseDate(game.releaseDate, now: now)
        guard let platform = game.platforms.first else { return date }
        return Text("\(date) · \(platform)")
    }

    static func releaseDate(_ date: Date?, now: Date = .now) -> Text {
        guard let date else { return Text("Date TBA") }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        var style = Date.FormatStyle(timeZone: .gmt).day().month(.abbreviated)
        if calendar.component(.year, from: date) != calendar.component(.year, from: now) {
            style = style.year()
        }
        return Text(verbatim: date.formatted(style))
    }

    /// "4.5 h · Indie".
    static func quickWin(_ win: QuickWin) -> Text {
        let hours = win.mainStoryHours.formatted(.number.precision(.fractionLength(0...1)))
        guard let genre = win.game.genres.first else { return Text("\(hours) h") }
        return Text("\(hours) h · \(genre)")
    }

    /// "Saved 3 weeks ago".
    static func forgotten(_ save: ForgottenSave) -> Text {
        Text("Saved \(save.weeksAgo) weeks ago")
    }
}
