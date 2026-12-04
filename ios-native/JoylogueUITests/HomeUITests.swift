import XCTest

nonisolated final class HomeUITests: XCTestCase {
    /// Tonight's Pick (plan §4 M2): Shuffle wraps around, the pick survives a relaunch, and
    /// Start playing moves on and announces it.
    @MainActor
    func testTonightsPick() {
        continueAfterFailure = false
        // `-resetStore` clears a pick a previous run left in the UI-testing preferences.
        var app = UITestApp.launch(seed: .demo, extraArguments: ["-resetStore"])
        let title = app.staticTexts["home.pick.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "Helldivers 2", "The newest want-to-play game is the first pick")

        let shuffle = app.buttons["home.pick.shuffle"]
        XCTAssertTrue(shuffle.exists)
        let expected = ["Red Dead Redemption 2", "It Takes Two", "Helldivers 2", "Red Dead Redemption 2"]
        for name in expected {
            shuffle.tap()
            XCTAssertTrue(waitUntil { title.label == name }, "Shuffle should show \(name), shows \(title.label)")
        }

        // The pick is kept across launches.
        app.terminate()
        app = UITestApp.launch(seed: .demo)
        let relaunchedTitle = app.staticTexts["home.pick.title"]
        XCTAssertTrue(relaunchedTitle.waitForExistence(timeout: 10))
        XCTAssertEqual(relaunchedTitle.label, "Red Dead Redemption 2")

        // Start playing moves the game to Playing and moves on. (The "Now playing …" toast is also
        // posted as a VoiceOver announcement; `HomeViewModelTests` checks it.)
        app.buttons["home.pick.start"].tap()
        XCTAssertTrue(waitUntil { relaunchedTitle.label == "Helldivers 2" }, "The pick moves on to the first game left")

        app.tabBars.firstMatch.buttons["Backlog"].tap()
        XCTAssertTrue(app.element("backlog.playing.25076").waitForExistence(timeout: 5), "Red Dead Redemption 2 is now playing")
        app.terminate()
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }

    /// An empty library shows a real empty state with the checklist.
    @MainActor
    func testEmptyHome() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty, extraArguments: ["-resetStore"])
        XCTAssertTrue(app.element("home.emptyState").waitForExistence(timeout: 10))
        XCTAssertTrue(app.element("home.gettingStarted").exists)
        app.buttons["home.gettingStarted.hide"].tap()
        XCTAssertTrue(waitUntil { !app.element("home.gettingStarted").exists })
        app.terminate()
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }

    /// "See all" opens the feed behind a rail.
    @MainActor
    func testComingSoonFeed() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .demo)
        let seeAll = app.buttons["home.rail.upcoming.seeAll"]
        XCTAssertTrue(seeAll.waitForExistence(timeout: 10))
        seeAll.scrollIntoView(in: app)
        seeAll.tap()
        XCTAssertTrue(app.buttons["feed.row.408607"].waitForExistence(timeout: 5))
        app.buttons["feed.row.408607"].tap()
        XCTAssertTrue(app.element("detail.screen").waitForExistence(timeout: 5))
    }
}

nonisolated final class SettingsUITests: XCTestCase {
    /// Settings opens from Home; appearance and platforms apply; Reset demo data refills an
    /// empty library.
    @MainActor
    func testSettings() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty, extraArguments: ["-resetStore"])
        let settings = app.buttons["home.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let pc = app.buttons["settings.platform.pc"]
        XCTAssertTrue(pc.waitForExistence(timeout: 5))
        XCTAssertFalse(pc.isSelected)
        pc.tap()
        XCTAssertTrue(waitUntil { pc.isSelected })
        let light = app.buttons["settings.appearance.light"]
        light.tap()
        XCTAssertTrue(waitUntil { light.isSelected })

        let reset = app.buttons["settings.reset"]
        reset.scrollIntoView(in: app)
        reset.tap()
        // The confirmation dialog reports its button twice; tap the one that is on screen.
        let confirmations = app.buttons.matching(identifier: "settings.reset.confirm")
        XCTAssertTrue(confirmations.firstMatch.waitForExistence(timeout: 5))
        let confirm = confirmations.allElementsBoundByIndex.first { $0.isHittable } ?? confirmations.firstMatch
        confirm.tap()
        XCTAssertTrue(waitUntil { !confirmations.firstMatch.exists }, "The dialog closes")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["home.pick.title"].waitForExistence(timeout: 5), "The demo backlog is back")
        app.terminate()
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }
}
