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
        XCTAssertTrue(app.otherElements["home.emptyState"].exists || app.buttons["home.emptyState.search"].exists)
    }

    @MainActor
    func testTabsShowTheirEmptyStates() {
        continueAfterFailure = false
        let app = UITestApp.launch()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))

        tabBar.buttons["Backlog"].tap()
        XCTAssertTrue(app.staticTexts["Your backlog is empty"].waitForExistence(timeout: 5))

        tabBar.buttons["Home"].tap()
        let searchButton = app.buttons["home.emptyState.search"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        searchButton.tap()
        XCTAssertTrue(app.staticTexts["Search for the game by title"].waitForExistence(timeout: 5))
    }
}
