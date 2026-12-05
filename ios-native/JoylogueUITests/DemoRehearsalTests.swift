import XCTest

/// The 15-minute demo (plan §9, `DEMO.md`) as one scripted run against the live proxy with
/// `-seed demo`, paced so a screen recording of it works as the backup video. Opt-in: runs only
/// when `DEMO=1` reaches the test process. Record it with `xcrun simctl io <device> recordVideo`
/// (see DEMO.md "Backup recording"). Leaves the on-disk store empty again.
nonisolated final class DemoRehearsalTests: XCTestCase {
    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DEMO"] == "1", "Set DEMO=1 to run the demo script")
    }

    @MainActor
    func testDemoScript() {
        continueAfterFailure = false
        var app = LiveFlowTests.launchLive(seed: "demo")
        pause(3)
        // The real app shows TipKit popovers; one would swallow the next tap.
        LiveFlowTests.dismissTip(app)
        pause(1)

        // 1. Core loop: search, zoom into detail, save, Playing, progress to 100, complete, rate.
        app.tab(.search).tap()
        pause(1)
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Balatro")
        let row = app.buttons["search.row.251833"]
        XCTAssertTrue(row.waitForExistence(timeout: 30), "Live search finds Balatro")
        pause(2)
        row.tap()
        let save = app.buttons["detail.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 30))
        pause(3)
        save.tap()
        pause(2)
        LiveFlowTests.closeBadgeReveals(app, timeout: 2)
        let statusMenu = app.buttons["detail.statusMenu"]
        statusMenu.tap()
        let playing = app.buttons["Playing"].firstMatch
        XCTAssertTrue(playing.waitForExistence(timeout: 5))
        pause(1)
        playing.tap()
        pause(2)
        let progressCard = app.element("detail.progress")
        progressCard.scrollIntoView(in: app)
        progressCard.tap()
        let arc = app.element("progress.arc")
        XCTAssertTrue(arc.waitForExistence(timeout: 5))
        pause(1)
        // Drag the arc most of the way round, then step to 100.
        let top = arc.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.07))
        let right = arc.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5))
        let bottom = arc.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.93))
        let left = arc.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5))
        top.press(forDuration: 0.1, thenDragTo: right, withVelocity: .slow, thenHoldForDuration: 0.1)
        right.press(forDuration: 0.1, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.1)
        bottom.press(forDuration: 0.1, thenDragTo: left, withVelocity: .slow, thenHoldForDuration: 0.3)
        pause(1)
        let increment = app.steppers["progress.stepper"].buttons.element(boundBy: 1)
        var taps = 0
        while app.alerts.count == 0, taps < 25 {
            increment.tap()
            taps += 1
        }
        let completeAlert = app.alerts.firstMatch
        XCTAssertTrue(completeAlert.waitForExistence(timeout: 5), "Mark as completed?")
        pause(2)
        completeAlert.buttons["Mark completed"].tap()
        let rateAlert = app.alerts["Game completed"]
        XCTAssertTrue(rateAlert.waitForExistence(timeout: 5))
        pause(2)
        rateAlert.buttons["Rate game"].tap()
        let control = app.element("rating.control")
        XCTAssertTrue(control.waitForExistence(timeout: 5))
        pause(1)
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.66, dy: 0.5)).tap()
        pause(1)
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)).tap()
        pause(2)
        app.buttons["rating.done"].tap()
        pause(2)
        LiveFlowTests.closeBadgeReveals(app)
        pause(1)

        // 2. Deciding what to play: Tonight's Pick, Shuffle, Start playing, rails.
        app.tab(.home).tap()
        let pickTitle = app.staticTexts["home.pick.title"]
        XCTAssertTrue(pickTitle.waitForExistence(timeout: 10))
        pause(2)
        LiveFlowTests.dismissTip(app)
        app.buttons["home.pick.shuffle"].tap()
        pause(2)
        app.buttons["home.pick.shuffle"].tap()
        pause(2)
        app.buttons["home.pick.start"].tap()
        pause(3)
        app.dragUp(0.6)
        pause(2)
        app.element("home.recommendation").scrollIntoView(in: app, maxSwipes: 10)
        pause(3)
        app.swipeDown(); app.swipeDown(); app.swipeDown()
        pause(1)

        // 3. Save at discovery: a YouTube trailer, matched on device, saved with its source.
        LiveFlowTests.dismissTip(app)
        LinkImportUITests.openLinkImport(app)
        pause(1)
        LinkImportUITests.submit(LiveFlowTests.youTubeTrailer, in: app)
        let matchTitle = app.staticTexts["addGame.match.title"]
        XCTAssertTrue(matchTitle.waitForExistence(timeout: 30), "The trailer resolves to a game")
        pause(3)
        let add = app.buttons["addGame.add"]
        add.scrollIntoView(in: app)
        add.tap()
        pause(2)
        // "Found in the Wild" (first game saved from a link).
        LiveFlowTests.closeBadgeReveals(app)
        app.buttons["addGame.details"].firstMatch.tap()
        let source = app.element("detail.source")
        if source.waitForExistence(timeout: 10) {
            source.scrollIntoView(in: app, maxSwipes: 8)
        }
        pause(3)

        // 5. Share: the game card, then a deep link back into the app.
        let share = app.buttons["detail.share"]
        app.swipeDown(); app.swipeDown()
        if share.waitForExistence(timeout: 20) {
            share.tap()
            pause(4)
            SharingUITests.dismissShareSheet(in: app)
        }
        pause(1)
        DeepLinkUITests().openLink(app, "joylogue-swift://game/1942")
        XCTAssertTrue(app.navigationBars["The Witcher 3: Wild Hunt"].waitForExistence(timeout: 20))
        pause(3)
        app.terminate()

        // 4. Accessibility: AX5 turns the rails into lists.
        app = launchAgain(extra: UITestApp.ax5Arguments)
        XCTAssertTrue(app.staticTexts["home.pick.title"].waitForExistence(timeout: 20))
        pause(3)
        app.dragUp(0.7)
        pause(2)
        app.dragUp(0.7)
        pause(3)
        app.terminate()

        // 7. German.
        app = launchAgain(language: "de")
        XCTAssertTrue(app.staticTexts["home.pick.title"].waitForExistence(timeout: 20))
        pause(3)
        app.tab(.backlog).tap()
        pause(3)
        app.terminate()
    }

    /// Relaunches on the same store (no reset, no seed) with other arguments.
    @MainActor
    private func launchAgain(language: String = "en", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-appearance", "dark", "-AppleLanguages", "(\(language))",
                               "-AppleLocale", language == "de" ? "de_DE" : "en_US"] + extra
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        return app
    }

    override func tearDown() async throws {
        await MainActor.run {
            let reset = XCUIApplication()
            reset.launchArguments = ["-seed", "empty", "-resetStore"]
            reset.launch()
            reset.terminate()
        }
    }

    /// Lets the recording breathe between steps.
    @MainActor
    private func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date.now.addingTimeInterval(seconds))
    }
}
