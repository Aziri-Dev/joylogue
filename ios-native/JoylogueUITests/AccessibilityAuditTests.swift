import XCTest

/// `performAccessibilityAudit()` on every screen, in light and dark (plan §4, check E).
nonisolated final class AccessibilityAuditTests: XCTestCase {
    @MainActor
    func testRootScreenAuditDark() throws {
        try auditRootTabs(appearance: .dark)
    }

    @MainActor
    func testRootScreenAuditLight() throws {
        try auditRootTabs(appearance: .light)
    }

    @MainActor
    private func auditRootTabs(appearance: UITestApp.Appearance) throws {
        let app = UITestApp.launch(appearance: appearance)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        for tab in ["Home", "Backlog", "Search"] {
            tabBar.buttons[tab].tap()
            XCTAssertTrue(tabBar.buttons[tab].isSelected, "\(tab) should be selected")
            if tab == "Search" {
                // The tab-bar search field animates in; audit once it has settled at full height.
                let field = app.searchFields.firstMatch
                XCTAssertTrue(waitUntil { field.exists && field.frame.height >= 30 }, "Search field never settled")
            }
            try app.performAccessibilityAudit { issue in
                Self.isKnownSystemIssue(issue)
            }
        }
    }

    /// The only tolerated finding: UIKit's own `UISearchBarTextField` is predicted to clip at
    /// larger Dynamic Type sizes (its height is fixed by the system). We don't control that view;
    /// our own views get the full audit. Returning `true` ignores the issue.
    private static func isKnownSystemIssue(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        issue.auditType == .textClipped && issue.element?.elementType == .searchField
    }

    /// Polls `condition` on the main actor until it holds or `timeout` passes.
    @MainActor
    private func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date.now.addingTimeInterval(timeout)
        while Date.now < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.1))
        }
        return condition()
    }
}
