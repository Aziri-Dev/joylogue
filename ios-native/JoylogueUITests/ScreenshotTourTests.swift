import XCTest

/// Opt-in screenshot tour of every M1 screen (for reviews and the milestone report). Runs only
/// when `SCREENSHOTS=1` reaches the test process:
/// `TEST_RUNNER_SCREENSHOTS=1 xcodebuild … -only-testing:JoylogueUITests/ScreenshotTourTests test`
/// Screenshots are kept as attachments in the result bundle
/// (`xcrun xcresulttool export attachments --path … --output-path …`).
nonisolated final class ScreenshotTourTests: XCTestCase {
    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SCREENSHOTS"] == "1", "Set SCREENSHOTS=1 to take screenshots")
    }

    @MainActor func testTourDark() { tour(prefix: "dark", appearance: .dark) }
    @MainActor func testTourLight() { tour(prefix: "light", appearance: .light) }
    @MainActor func testTourAX5() {
        tour(prefix: "ax5", appearance: .dark, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
    }

    /// Search with the network failing: offline error with Retry, banner, backlog still works.
    @MainActor
    func testOffline() {
        let app = UITestApp.launch(seed: .demo, extraArguments: ["-simulateOffline"])
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["Search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Hades\n")
        XCTAssertTrue(app.buttons["stateView.retry"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.element("root.offlineBanner").exists)
        snap(app, "offline-search")
        tabBar.buttons["Backlog"].tap()
        XCTAssertTrue(app.element("backlog.playing.119133").waitForExistence(timeout: 5))
        snap(app, "offline-backlog")
        app.buttons["backlog.playing.1877"].tap()
        XCTAssertTrue(app.buttons["detail.statusMenu"].waitForExistence(timeout: 5), "Saved games open offline")
        snap(app, "offline-detail")
    }

    /// The core loop against the live proxy (no stubs). Needs network.
    @MainActor
    func testLiveCoreLoop() {
        let app = XCUIApplication()
        app.launchArguments = ["-seed", "empty", "-resetStore", "-disableAnimations", "-appearance", "dark",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let skip = app.buttons["onboarding.skip"]
        if skip.waitForExistence(timeout: 5) { skip.tap() }
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["Search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Hades")
        let row = app.buttons["search.row.113112"]
        XCTAssertTrue(row.waitForExistence(timeout: 20), "Live search finds Hades")
        sleep(2)
        snap(app, "live-search")
        row.tap()
        XCTAssertTrue(app.buttons["detail.save"].waitForExistence(timeout: 20))
        app.buttons["detail.save"].tap()
        sleep(2)
        snap(app, "live-detail")
        app.element("detail.progress").scrollIntoView(in: app)
        snap(app, "live-detail-sections")
        tabBar.buttons["Backlog"].tap()
        sleep(2)
        snap(app, "live-backlog")
        app.terminate()
        // Leave the on-disk store empty again.
        let reset = XCUIApplication()
        reset.launchArguments = ["-seed", "empty", "-resetStore"]
        reset.launch()
        reset.terminate()
    }

    @MainActor
    private func tour(prefix: String, appearance: UITestApp.Appearance, extra: [String] = []) {
        let app = UITestApp.launch(appearance: appearance, seed: .demo, extraArguments: extra)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))

        tabBar.buttons["Backlog"].tap()
        XCTAssertTrue(app.element("backlog.playing.119133").waitForExistence(timeout: 5))
        snap(app, "\(prefix)-backlog")
        app.swipeUp()
        snap(app, "\(prefix)-backlog-library")

        let completed = app.buttons["backlog.status.completed"]
        completed.scrollIntoView(in: app)
        completed.tap()
        XCTAssertTrue(app.buttons["collection.item.113112"].waitForExistence(timeout: 5))
        snap(app, "\(prefix)-collection-grid")
        app.buttons["collection.viewMenu"].tap()
        app.buttons["Shelf"].firstMatch.tap()
        snap(app, "\(prefix)-collection-shelf")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        tabBar.buttons["Search"].tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Hades\n")
        XCTAssertTrue(app.buttons["search.row.113112"].waitForExistence(timeout: 5))
        snap(app, "\(prefix)-search")

        app.buttons["search.row.113112"].tap()
        XCTAssertTrue(app.buttons["detail.statusMenu"].waitForExistence(timeout: 5))
        snap(app, "\(prefix)-detail")
        app.swipeUp()
        snap(app, "\(prefix)-detail-sections")
        app.element("detail.progress").scrollIntoView(in: app)

        app.element("detail.progress").tap()
        XCTAssertTrue(app.element("progress.arc").waitForExistence(timeout: 5))
        snap(app, "\(prefix)-progress")
        app.buttons["progress.done"].tap()

        app.buttons["detail.rate"].tap()
        XCTAssertTrue(app.element("rating.control").waitForExistence(timeout: 5))
        snap(app, "\(prefix)-rating")
        app.terminate()

        let onboarding = UITestApp.launch(appearance: appearance, extraArguments: extra + ["-resetStore", "-onboarding"])
        XCTAssertTrue(onboarding.buttons["onboarding.skip"].waitForExistence(timeout: 10))
        onboarding.buttons["onboarding.platform.playstation"].tap()
        snap(onboarding, "\(prefix)-onboarding")
        onboarding.terminate()
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }

    @MainActor
    private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
