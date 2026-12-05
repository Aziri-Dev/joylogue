import XCTest

/// Share cards reach the system share sheet (plan §4 M3 acceptance, demo step 5).
nonisolated final class SharingUITests: XCTestCase {
    /// Game detail → Share → the share sheet with the card image.
    @MainActor
    func testGameCardOpensTheShareSheet() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .demo)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        DeepLinkUITests().openLink(app, "joylogue-swift://game/113112")
        let share = app.buttons["detail.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 10), "The card renders once the detail loads")
        share.tap()
        Self.assertShareSheet(in: app, named: "Share sheet: game card")
        // Copy exports the image: that's a share.
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Copy' OR identifier == 'Copy'")).firstMatch.tap()

        // The share earned "Spread the Word" (stored silently: reveals are off in UI tests).
        DeepLinkUITests().openLink(app, "joylogue-swift://tonight")
        XCTAssertTrue(app.staticTexts["home.pick.title"].waitForExistence(timeout: 10))
        app.buttons["home.badges"].tap()
        let badge = app.buttons["badges.row.spread-the-word"]
        XCTAssertTrue(app.buttons["badges.row.first-save"].waitForExistence(timeout: 10))
        badge.scrollIntoView(in: app)
        XCTAssertEqual(badge.label, "Spread the Word, Earned")
    }

    /// Playing status list → Share → share sheet; Settings offers Playing now and Top rated.
    @MainActor
    func testListCardsFromStatusListAndSettings() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .demo)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        DeepLinkUITests().openLink(app, "joylogue-swift://backlog/playing")
        let share = app.buttons["collection.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 10))
        share.tap()
        Self.assertShareSheet(in: app, named: "Share sheet: Playing now")
        Self.dismissShareSheet(in: app)

        DeepLinkUITests().openLink(app, "joylogue-swift://tonight")
        XCTAssertTrue(app.staticTexts["home.pick.title"].waitForExistence(timeout: 10))
        app.buttons["home.settings"].tap()
        XCTAssertTrue(app.element("settings.screen").waitForExistence(timeout: 10))
        let topRated = app.buttons["settings.share.topRated"]
        topRated.scrollIntoView(in: app)
        XCTAssertTrue(topRated.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["settings.share.playingNow"].exists)
        topRated.tap()
        Self.assertShareSheet(in: app, named: "Share sheet: Top rated")
    }

    /// The share sheet is system UI: wait for its Copy action, then keep a screenshot.
    @MainActor
    static func assertShareSheet(in app: XCUIApplication, named name: String, timeout: TimeInterval = 10) {
        let copy = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Copy' OR identifier == 'Copy'")).firstMatch
        let sheet = app.otherElements["ActivityListView"]
        let appeared = XCTWaiter().wait(for: [
            XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in copy.exists || sheet.exists }, object: nil),
        ], timeout: timeout)
        XCTAssertEqual(appeared, .completed, "The share sheet should appear")
        RunLoop.current.run(until: Date.now.addingTimeInterval(1))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        XCTContext.runActivity(named: name) { $0.add(attachment) }
    }

    /// The iOS 26 share sheet is a popover: a tap outside it closes it.
    @MainActor
    static func dismissShareSheet(in app: XCUIApplication) {
        let copy = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Copy' OR identifier == 'Copy'")).firstMatch
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()
        let closed = XCTWaiter().wait(for: [
            XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !copy.exists }, object: nil),
        ], timeout: 5)
        XCTAssertEqual(closed, .completed, "The share sheet should close")
    }
}
