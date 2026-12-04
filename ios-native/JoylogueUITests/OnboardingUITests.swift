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

    @MainActor
    func testContinueSavesPlatforms() {
        continueAfterFailure = false
        let app = UITestApp.launch(extraArguments: ["-resetStore", "-onboarding"])
        let continueButton = app.buttons["onboarding.continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 10))
        XCTAssertFalse(continueButton.isEnabled, "Continue needs a platform")
        app.buttons["onboarding.platform.pc"].tap()
        XCTAssertTrue(app.buttons["onboarding.platform.pc"].isSelected)
        continueButton.tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 5))
        app.terminate()
        // Leave the shared UI-testing suite clean for other tests.
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }
}
