/// Accessibility identifiers used by UI tests (plan §3.6). Never shown to users.
enum A11yID {
    enum Root {
        static let tabView = "root.tabView"
    }

    enum Home {
        static let emptyState = "home.emptyState"
        static let searchButton = "home.emptyState.search"
    }

    enum Backlog {
        static let emptyState = "backlog.emptyState"
        static let searchButton = "backlog.emptyState.search"
    }

    enum Search {
        static let emptyState = "search.emptyState"
    }

    enum StateView {
        static let retry = "stateView.retry"
    }
}
