import XCTest

nonisolated final class OnboardingUITests: XCTestCase {
    /// Once skipped, the onboarding gate never comes back (plan §7).
    @MainActor
    func testOnboardingSkipNeverShownAgain() {
        continueAfterFailure = false
        let first = UITestApp.launch(extraArguments: ["-resetStore", "-onboarding"])
        let skip = first.buttons["onboarding.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10), "Onboarding shows on a fresh install")
        skip.tap()
        XCTAssertTrue(first.tabBars.firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(first.buttons["onboarding.skip"].exists)
        first.terminate()

        let second = UITestApp.launch(extraArguments: ["-onboarding"])
        XCTAssertTrue(second.tabBars.firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(second.element("onboarding.screen").exists, "Skipped onboarding must not return")
    }

    /// The whole flow: welcome → platforms → a starting point → a rating → Home, with the game
    /// saved as Completed; it never comes back.
    @MainActor
    func testFullOnboardingSavesTheFirstGame() {
        continueAfterFailure = false
        var app = UITestApp.launch(extraArguments: ["-resetStore", "-onboarding"])
        let start = app.buttons["onboarding.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()

        let continueButton = app.buttons["onboarding.continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5))
        XCTAssertFalse(continueButton.isEnabled, "Continue needs a platform")
        app.buttons["onboarding.platform.pc"].tap()
        XCTAssertTrue(app.buttons["onboarding.platform.pc"].isSelected)
        continueButton.tap()

        let hades = app.buttons["onboarding.startingPoint.113112"]
        XCTAssertTrue(hades.waitForExistence(timeout: 5))
        hades.tap()

        let rating = app.element("rating.control")
        XCTAssertTrue(rating.waitForExistence(timeout: 5))
        rating.swipeUp() // VoiceOver-style adjustment isn't available; drag instead.
        rating.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        let finish = app.buttons["onboarding.finish"]
        finish.scrollIntoView(in: app)
        finish.tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 5))

        app.tabBars.firstMatch.buttons["Backlog"].tap()
        XCTAssertTrue(app.buttons["backlog.status.completed"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["backlog.status.completed"].label.contains("1"), "Hades is saved as Completed")
        app.terminate()

        app = UITestApp.launch(extraArguments: ["-onboarding"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.element("onboarding.screen").exists, "Finished onboarding must not return")
        app.terminate()
        // Leave the shared UI-testing suite clean for other tests.
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }
}
