import XCTest

nonisolated final class BrowseUITests: XCTestCase {
    /// Search tab with an empty query: a genre opens its games, a game opens its detail, and
    /// "View all platforms" lists every platform with a working search.
    @MainActor
    func testBrowseGenresAndPlatforms() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty)
        app.tabBars.firstMatch.buttons["Search"].tap()
        XCTAssertTrue(app.element("browse.screen").waitForExistence(timeout: 10))

        let rpg = app.buttons["browse.genre.12"]
        rpg.scrollIntoView(in: app)
        rpg.tap()
        let witcher = app.buttons["browse.row.1942"]
        XCTAssertTrue(witcher.waitForExistence(timeout: 5))
        witcher.tap()
        XCTAssertTrue(app.element("detail.screen").waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let allPlatforms = app.buttons["browse.allPlatforms"]
        XCTAssertTrue(allPlatforms.waitForExistence(timeout: 5))
        allPlatforms.tap()
        XCTAssertTrue(app.buttons["browse.platform.playstation-5"].waitForExistence(timeout: 5))
        let field = app.searchFields.firstMatch
        field.tap()
        field.typeText("game boy\n")
        XCTAssertTrue(app.buttons["browse.platform.game-boy-color"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["browse.platform.playstation-5"].exists)
        app.buttons["browse.platform.game-boy-color"].tap()
        XCTAssertTrue(app.element("browse.results").waitForExistence(timeout: 5))
    }
}
