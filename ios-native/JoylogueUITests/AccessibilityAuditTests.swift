import XCTest

/// `performAccessibilityAudit()` on every M1 screen, in light and dark (plan §4, check E).
nonisolated final class AccessibilityAuditTests: XCTestCase {
    @MainActor func testRootScreenAuditDark() throws { try auditRootTabs(appearance: .dark) }
    @MainActor func testRootScreenAuditLight() throws { try auditRootTabs(appearance: .light) }
    @MainActor func testCoreLoopScreensAuditDark() throws { try auditCoreLoop(appearance: .dark) }
    @MainActor func testCoreLoopScreensAuditLight() throws { try auditCoreLoop(appearance: .light) }
    @MainActor func testOnboardingAuditDark() throws { try auditOnboarding(appearance: .dark) }
    @MainActor func testOnboardingAuditLight() throws { try auditOnboarding(appearance: .light) }

    /// Empty states of the three tabs.
    @MainActor
    private func auditRootTabs(appearance: UITestApp.Appearance) throws {
        let app = UITestApp.launch(appearance: appearance, seed: .empty)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        for tab in ["Home", "Backlog", "Search"] {
            tabBar.buttons[tab].tap()
            XCTAssertTrue(tabBar.buttons[tab].isSelected, "\(tab) should be selected")
            if tab == "Search" { waitForSearchField(app) }
            try audit(app, "\(tab) (empty)")
        }
    }

    /// Backlog, collection (grid and shelf), progress, search results, detail and rating.
    @MainActor
    private func auditCoreLoop(appearance: UITestApp.Appearance) throws {
        continueAfterFailure = false
        let app = UITestApp.launch(appearance: appearance, seed: .demo)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))

        tabBar.buttons["Backlog"].tap()
        XCTAssertTrue(app.element("backlog.playing.119133").waitForExistence(timeout: 5))
        try audit(app, "Backlog")

        let completed = app.buttons["backlog.status.completed"]
        completed.scrollIntoView(in: app)
        completed.tap()
        XCTAssertTrue(app.buttons["collection.item.113112"].waitForExistence(timeout: 5))
        try audit(app, "Collection grid")
        app.buttons["collection.viewMenu"].tap()
        app.buttons["Shelf"].firstMatch.tap()
        XCTAssertTrue(app.buttons["collection.item.113112"].waitForExistence(timeout: 5))
        try audit(app, "Collection shelf")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // The first Playing Now card (newest: Cyberpunk 2077) is the one on screen.
        app.swipeDown()
        let progressButton = app.buttons["backlog.playing.1877.progress"]
        XCTAssertTrue(progressButton.waitForExistence(timeout: 5))
        progressButton.tap()
        XCTAssertTrue(app.element("progress.arc").waitForExistence(timeout: 5))
        try audit(app, "Progress sheet")
        app.buttons["progress.done"].tap()

        tabBar.buttons["Search"].tap()
        let field = waitForSearchField(app)
        field.tap()
        // Submit, so the keyboard and UIKit's in-field clear button (a system control with a small
        // hit area) are gone and the audit covers the results themselves.
        field.typeText("Hades\n")
        XCTAssertTrue(app.buttons["search.row.113112"].waitForExistence(timeout: 5))
        try audit(app, "Search results")

        app.buttons["search.row.113112"].tap()
        XCTAssertTrue(app.buttons["detail.statusMenu"].waitForExistence(timeout: 5))
        try audit(app, "Game detail")

        app.buttons["detail.rate"].tap()
        XCTAssertTrue(app.element("rating.control").waitForExistence(timeout: 5))
        try audit(app, "Rating sheet")
    }

    @MainActor
    private func auditOnboarding(appearance: UITestApp.Appearance) throws {
        let app = UITestApp.launch(appearance: appearance, extraArguments: ["-resetStore", "-onboarding"])
        XCTAssertTrue(app.buttons["onboarding.skip"].waitForExistence(timeout: 10))
        app.buttons["onboarding.platform.playstation"].tap()
        try audit(app, "Onboarding")
        app.terminate()
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }

    @MainActor
    private func audit(_ app: XCUIApplication, _ screen: String) throws {
        XCTContext.runActivity(named: "Audit \(screen)") { _ in }
        try app.performAccessibilityAudit { issue in
            let ignored = Self.isKnownSystemIssue(issue)
            if !ignored {
                print("AUDIT [\(screen)] \(issue.compactDescription) | \(issue.detailedDescription) | \(String(describing: issue.element))")
            }
            return ignored
        }
    }

    /// The tab-bar search field animates in; audit once it has settled at full height.
    @MainActor
    @discardableResult
    private func waitForSearchField(_ app: XCUIApplication) -> XCUIElement {
        let field = app.searchFields.firstMatch
        XCTAssertTrue(waitUntil { field.exists && field.frame.height >= 30 }, "Search field never settled")
        return field
    }

    /// The only tolerated finding: UIKit's own `UISearchBarTextField` is predicted to clip at
    /// larger Dynamic Type sizes (its height is fixed by the system). We don't control that view;
    /// our own views get the full audit. Returning `true` ignores the issue.
    private static func isKnownSystemIssue(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        issue.auditType == .textClipped && issue.element?.elementType == .searchField
    }
}
