import XCTest

nonisolated final class GameDetailExtrasUITests: XCTestCase {
    /// Playtime, links, screenshots (viewer with paging and Close) and the trailer link on the
    /// recorded Hades detail.
    @MainActor
    func testDetailExtrasAndScreenshotViewer() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty)
        GameDetailExtrasUITests.openHadesDetail(app)

        let playtime = app.element("detail.playtime")
        playtime.scrollIntoView(in: app)
        XCTAssertTrue(playtime.exists)
        XCTAssertTrue(app.staticTexts["Main story"].exists)
        let links = app.element("detail.links")
        links.scrollIntoView(in: app)
        XCTAssertTrue(app.links.matching(identifier: "detail.link.supergiantgames.com").firstMatch.exists
            || app.element("detail.link.supergiantgames.com").exists, "The official website comes first")

        let firstScreenshot = app.buttons["detail.screenshot.0"]
        firstScreenshot.scrollIntoView(in: app, maxSwipes: 10)
        firstScreenshot.tap()
        let position = app.staticTexts["screenshots.position"]
        XCTAssertTrue(position.waitForExistence(timeout: 5))
        XCTAssertEqual(position.label, "1 of 10")
        XCTAssertFalse(app.buttons["screenshots.previous"].isEnabled)
        app.buttons["screenshots.next"].tap()
        XCTAssertTrue(waitUntil { position.label == "2 of 10" })
        app.buttons["screenshots.close"].tap()
        XCTAssertTrue(waitUntil { !app.element("screenshots.viewer").exists })

        let trailer = app.element("detail.trailer")
        trailer.scrollIntoView(in: app, maxSwipes: 10)
        XCTAssertTrue(trailer.exists)
    }

    /// Search tab → "Hades" → the recorded detail.
    @MainActor
    static func openHadesDetail(_ app: XCUIApplication) {
        app.tabBars.firstMatch.buttons["Search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("Hades\n")
        let row = app.buttons["search.row.113112"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.element("detail.screen").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["detail.save"].waitForExistence(timeout: 5))
    }
}
