import Observation
import SwiftUI

/// The tabs of the root `TabView`.
enum AppTab: Hashable, CaseIterable {
    case home, backlog, search
}

/// Navigation state for the whole app: tab selection, one path per tab, the presented sheet and
/// the search text. Deep-link routing is added in M3.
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

    func present(_ sheet: AppSheet) {
        self.sheet = sheet
    }
}
