import XCTest

nonisolated final class RootTabsUITests: XCTestCase {
    @MainActor
    func testThreeTabsExist() {
        continueAfterFailure = false
        let app = UITestApp.launch()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        for label in ["Home", "Backlog", "Search"] {
            XCTAssertTrue(tabBar.buttons[label].exists, "Missing tab \(label)")
        }
        XCTAssertTrue(app.element("home.emptyState").exists || app.buttons["home.emptyState.search"].exists)
    }

    @MainActor
    func testTabsShowTheirEmptyStates() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))

        tabBar.buttons["Backlog"].tap()
        XCTAssertTrue(app.staticTexts["Your backlog is empty"].waitForExistence(timeout: 5))

        tabBar.buttons["Home"].tap()
        let searchButton = app.buttons["home.emptyState.search"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        searchButton.tap()
        XCTAssertTrue(app.element("browse.screen").waitForExistence(timeout: 5), "Under two characters, Search browses")
    }

    @MainActor
    func testDemoSeedFillsTheBacklog() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .demo)
        app.tabBars.firstMatch.buttons["Backlog"].tap()
        XCTAssertTrue(app.element("backlog.playing.119133").waitForExistence(timeout: 5), "Elden Ring is playing")
        XCTAssertTrue(app.element("backlog.status.completed").exists)
    }
}
