import Observation
import SwiftUI

/// The tabs of the root `TabView`.
enum AppTab: Hashable, CaseIterable {
    case home, backlog, search
}

/// Navigation state for the whole app. M0 skeleton: tab selection and one path per tab.
/// Destinations and deep-link routing are added with the features that need them.
@MainActor
@Observable
final class AppRouter {
    var selectedTab: AppTab
    var homePath = NavigationPath()
    var backlogPath = NavigationPath()
    var searchPath = NavigationPath()
    /// Text of the tab-bar search field (`Tab(role: .search)`).
    var searchQuery = ""

    init(selectedTab: AppTab = .home) {
        self.selectedTab = selectedTab
    }

    func show(_ tab: AppTab) {
        selectedTab = tab
    }
}
