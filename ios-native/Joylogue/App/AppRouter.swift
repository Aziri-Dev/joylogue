import Observation
import SwiftUI

/// The tabs of the root `TabView`.
enum AppTab: Hashable, CaseIterable {
    case home, backlog, search
}

/// Navigation state for the whole app: tab selection, one path per tab, the presented sheet and
/// the search text. Deep links are routed by `open(_:)`.
@MainActor
@Observable
final class AppRouter {
    var selectedTab: AppTab
    var homePath = NavigationPath()
    var backlogPath = NavigationPath()
    var searchPath = NavigationPath()
    /// Text of the tab-bar search field (`Tab(role: .search)`).
    var searchQuery = ""
    /// The sheet presented over the current tab (progress, rating).
    var sheet: AppSheet?
    /// A link kept for games added from Search after link import fell back to it (plan §2.7:
    /// every path keeps `sourceURL`). Cleared from the Search banner or after one save.
    var searchSourceURL: URL?

    init(selectedTab: AppTab = .home) {
        self.selectedTab = selectedTab
    }

    func show(_ tab: AppTab) {
        selectedTab = tab
    }

    /// Pushes `route` on the selected tab.
    func push(_ route: AppRoute) {
        switch selectedTab {
        case .home: homePath.append(route)
        case .backlog: backlogPath.append(route)
        case .search: searchPath.append(route)
        }
    }

    /// Pops the top screen of the selected tab.
    func pop() {
        switch selectedTab {
        case .home: if !homePath.isEmpty { homePath.removeLast() }
        case .backlog: if !backlogPath.isEmpty { backlogPath.removeLast() }
        case .search: if !searchPath.isEmpty { searchPath.removeLast() }
        }
    }

    /// Link import found no match: closes it and opens Search with the extracted title, keeping
    /// the link for the game the user adds there.
    func searchFallback(query: String?, sourceURL: URL) {
        pop()
        selectedTab = .search
        searchPath = NavigationPath()
        searchQuery = query ?? ""
        searchSourceURL = sourceURL
    }

    func present(_ sheet: AppSheet) {
        self.sheet = sheet
    }

    /// Routes a deep link (plan §2.6): closes the sheet, switches the tab and pushes.
    /// - `game`: pushes the detail on the selected tab, so Back returns to where the user was.
    /// - `backlog`: the Backlog tab, showing the status collection when there is a status.
    /// - `add`: Home with link import resolving the link.
    /// - `tonight`: Home at its root (Tonight's Pick is at the top).
    func open(_ link: DeepLink) {
        sheet = nil
        switch link {
        case .game(let id):
            push(.game(id: id, preview: nil))
        case .backlog(let status):
            selectedTab = .backlog
            backlogPath = NavigationPath()
            if let status { backlogPath.append(AppRoute.collection(status: status)) }
        case .add(let url):
            selectedTab = .home
            let route = AppRoute.addFromLink(url: url)
            guard !homePath.isEmpty else {
                homePath.append(route)
                return
            }
            // Pop first, then push: a screen replaced at the same stack position keeps its
            // `@State` (the old link import), and `.id` on it crashed SwiftUI in testing.
            homePath = NavigationPath()
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(400))
                self?.homePath.append(route)
            }
        case .tonight:
            selectedTab = .home
            homePath = NavigationPath()
        }
    }
}
