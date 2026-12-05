import XCTest

/// Badges [Could]: the reveal after the first save, the gallery and a badge's detail.
nonisolated final class BadgesUITests: XCTestCase {
    @MainActor
    func testFirstSaveRevealsBadgeAndOpensGallery() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty, extraArguments: ["-badgeReveals"])
        Self.saveHadesAndWaitForReveal(app)
        XCTAssertEqual(app.staticTexts["badges.reveal.title"].label, "First Save")

        app.buttons["badges.reveal.seeAll"].tap()
        let row = app.buttons["badges.row.first-save"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(row.label.contains("Earned"), row.label)
        XCTAssertEqual(app.buttons["badges.row.press-start"].label, "Press Start, Locked, 0 of 1")
        row.tap()
        XCTAssertTrue(app.element("badges.detail").waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["First Save"].exists)
    }

    /// Search → quick add Hades → the "First Save" reveal.
    @MainActor
    static func saveHadesAndWaitForReveal(_ app: XCUIApplication) {
        app.tabBars.firstMatch.buttons["Search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("Hades\n")
        let add = app.buttons["search.row.113112.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        XCTAssertTrue(app.staticTexts["badges.reveal.title"].waitForExistence(timeout: 10))
    }
}
