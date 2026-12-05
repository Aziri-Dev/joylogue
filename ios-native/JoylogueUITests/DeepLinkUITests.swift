import XCTest

/// `joylogue-swift://…` links opened while the app runs (plan §4 M3, demo step 5).
nonisolated final class DeepLinkUITests: XCTestCase {
    /// `game/<id>` opens the detail; `backlog/<status>` switches tabs; an invalid link does nothing.
    @MainActor
    func testDeepLinksOpenDetailAndCollection() throws {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .demo)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))

        openLink(app, "joylogue-swift://game/1942")
        XCTAssertTrue(app.element("detail.screen").waitForExistence(timeout: 10))
        XCTAssertTrue(app.navigationBars["The Witcher 3: Wild Hunt"].waitForExistence(timeout: 5))

        openLink(app, "joylogue-swift://backlog/completed")
        XCTAssertTrue(app.buttons["collection.item.113112"].waitForExistence(timeout: 10), "Hades is completed in the demo backlog")
        XCTAssertTrue(app.tabBars.firstMatch.buttons["Backlog"].isSelected)

        // An unknown route leaves the screen as it is.
        openLink(app, "joylogue-swift://nowhere/1")
        XCTAssertTrue(app.buttons["collection.item.113112"].waitForExistence(timeout: 5))

        openLink(app, "joylogue-swift://tonight")
        XCTAssertTrue(app.staticTexts["home.pick.title"].waitForExistence(timeout: 10))
    }

    /// Opens `string` through the system, as `xcrun simctl openurl` does, so the running app gets
    /// it in `.onOpenURL` (`XCUIApplication.open` relaunches the app instead). Confirms the
    /// system's "Open in Joylogue?" prompt when it appears.
    @MainActor
    func openLink(_ app: XCUIApplication, _ string: String) {
        guard let url = URL(string: string) else { return XCTFail("Invalid URL \(string)") }
        XCUIDevice.shared.system.open(url)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let open = springboard.buttons["Open"]
        if open.waitForExistence(timeout: 2) { open.tap() }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
    }
}
