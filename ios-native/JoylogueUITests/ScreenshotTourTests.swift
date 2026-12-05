import XCTest

/// Opt-in screenshot tour of every M1, M2 and M3 screen plus the empty, error and offline states
/// (for reviews and the milestone report); each shot also attaches the accessibility hierarchy.
/// `TEST_RUNNER_UITEST_LANGUAGE=de` runs it in German (see `UITestApp`). Runs only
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
        tour(prefix: "ax5", appearance: .dark, extra: UITestApp.ax5Arguments)
    }

    @MainActor func testM3TourDark() { m3Tour(prefix: "m3-dark", appearance: .dark) }
    @MainActor func testM3TourLight() { m3Tour(prefix: "m3-light", appearance: .light) }
    @MainActor func testM3TourAX5() {
        m3Tour(prefix: "m3-ax5", appearance: .dark, extra: UITestApp.ax5Arguments)
    }

    @MainActor func testM2TourDark() { m2Tour(prefix: "m2-dark", appearance: .dark) }
    @MainActor func testM2TourLight() { m2Tour(prefix: "m2-light", appearance: .light) }
    @MainActor func testM2TourAX5() { m2Tour(prefix: "m2-ax5", appearance: .dark, extra: UITestApp.ax5Arguments) }

    @MainActor func testStatesTourDark() { statesTour(prefix: "states-dark", appearance: .dark) }
    @MainActor func testStatesTourAX5() { statesTour(prefix: "states-ax5", appearance: .dark, extra: UITestApp.ax5Arguments) }

    /// M2: Home (Tonight's Pick, rails, Because you liked), a feed, Settings, Browse, a genre, the
    /// platform list, the detail extras and the screenshot viewer, and every onboarding step.
    @MainActor
    private func m2Tour(prefix: String, appearance: UITestApp.Appearance, extra: [String] = []) {
        let app = UITestApp.launch(appearance: appearance, seed: .demo, extraArguments: extra)
        XCTAssertTrue(app.staticTexts["home.pick.title"].waitForExistence(timeout: 10))
        snap(app, "\(prefix)-home")
        app.dragUp(0.6)
        snap(app, "\(prefix)-home-rails")
        let recommendation = app.element("home.recommendation")
        recommendation.scrollIntoView(in: app, maxSwipes: 10)
        snap(app, "\(prefix)-home-recommendation")
        app.dragUp(0.6)
        snap(app, "\(prefix)-home-end")
        app.swipeDown(); app.swipeDown(); app.swipeDown()
        let seeAll = app.buttons["home.rail.upcoming.seeAll"]
        seeAll.scrollIntoView(in: app)
        seeAll.tap()
        XCTAssertTrue(app.buttons["feed.row.408607"].waitForExistence(timeout: 5))
        snap(app, "\(prefix)-feed")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.swipeDown(); app.swipeDown(); app.swipeDown()
        let settings = app.buttons["home.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        XCTAssertTrue(app.buttons["settings.platform.pc"].waitForExistence(timeout: 5))
        snap(app, "\(prefix)-settings")
        app.dragUp(0.6)
        snap(app, "\(prefix)-settings-middle")
        let rate = app.buttons["settings.rate"]
        rate.scrollIntoView(in: app, maxSwipes: 10)
        app.dragUp(0.6)
        snap(app, "\(prefix)-settings-end")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.tab(.search).tap()
        XCTAssertTrue(app.element("browse.screen").waitForExistence(timeout: 5))
        sleep(1)
        snap(app, "\(prefix)-browse")
        let genre = app.buttons["browse.genre.12"]
        genre.scrollIntoView(in: app, maxSwipes: 10)
        snap(app, "\(prefix)-browse-genres")
        genre.tap()
        XCTAssertTrue(app.buttons["browse.row.1942"].waitForExistence(timeout: 5))
        snap(app, "\(prefix)-browse-results")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.swipeDown(); app.swipeDown(); app.swipeDown(); app.swipeDown()
        let allPlatforms = app.buttons["browse.allPlatforms"]
        allPlatforms.scrollIntoView(in: app, maxSwipes: 14)
        allPlatforms.tap()
        // Any platform row (at AX5 "PlayStation 5" is below the fold).
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'browse.platform.'")).firstMatch.waitForExistence(timeout: 5))
        snap(app, "\(prefix)-platforms")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.terminate()

        let detail = UITestApp.launch(appearance: appearance, seed: .empty, extraArguments: extra)
        GameDetailExtrasUITests.openHadesDetail(detail)
        for section in ["detail.playtime", "detail.links", "detail.screenshots"] {
            let element = detail.element(section)
            element.scrollIntoView(in: detail, maxSwipes: 12)
            snap(detail, "\(prefix)-\(section.replacingOccurrences(of: ".", with: "-"))")
        }
        detail.dragUp(0.6)
        snap(detail, "\(prefix)-detail-end")
        let screenshot = detail.buttons["detail.screenshot.0"]
        screenshot.scrollIntoView(in: detail)
        screenshot.tap()
        XCTAssertTrue(detail.staticTexts["screenshots.position"].waitForExistence(timeout: 5))
        snap(detail, "\(prefix)-screenshot-viewer")
        detail.terminate()

        let onboarding = UITestApp.launch(appearance: appearance, extraArguments: extra + ["-resetStore", "-onboarding"])
        XCTAssertTrue(onboarding.buttons["onboarding.start"].waitForExistence(timeout: 10))
        snap(onboarding, "\(prefix)-onboarding-welcome")
        onboarding.buttons["onboarding.start"].tap()
        XCTAssertTrue(onboarding.buttons["onboarding.platform.playstation"].waitForExistence(timeout: 5))
        onboarding.buttons["onboarding.platform.playstation"].tap()
        snap(onboarding, "\(prefix)-onboarding-platforms")
        let next = onboarding.buttons["onboarding.continue"]
        next.scrollIntoView(in: onboarding)
        next.tap()
        XCTAssertTrue(onboarding.buttons["onboarding.startingPoint.113112"].waitForExistence(timeout: 5))
        snap(onboarding, "\(prefix)-onboarding-first-game")
        onboarding.buttons["onboarding.startingPoint.113112"].tap()
        XCTAssertTrue(onboarding.element("rating.control").waitForExistence(timeout: 5))
        snap(onboarding, "\(prefix)-onboarding-rating")
        onboarding.terminate()
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }

    /// Empty, error and offline states: Home, Backlog and a collection with nothing saved, and the
    /// offline Home, search, detail and link import.
    @MainActor
    private func statesTour(prefix: String, appearance: UITestApp.Appearance, extra: [String] = []) {
        let app = UITestApp.launch(appearance: appearance, seed: .empty, extraArguments: extra)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        sleep(1)
        snap(app, "\(prefix)-home-empty")
        app.dragUp(0.6)
        snap(app, "\(prefix)-home-empty-end")
        app.tab(.backlog).tap()
        sleep(1)
        snap(app, "\(prefix)-backlog-empty")
        app.dragUp(0.6)
        snap(app, "\(prefix)-backlog-empty-end")
        let completed = app.buttons["backlog.status.completed"]
        completed.scrollIntoView(in: app)
        if completed.exists {
            completed.tap()
            XCTAssertTrue(app.element("collection.emptyState").waitForExistence(timeout: 5))
            snap(app, "\(prefix)-collection-empty")
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        // "No games found" can't be reached here: the search fixture answers every query. Its
        // previews (SearchView "Empty") cover it.
        app.terminate()

        let offline = UITestApp.launch(appearance: appearance, seed: .demo, extraArguments: extra + ["-simulateOffline"])
        XCTAssertTrue(offline.tabBars.firstMatch.waitForExistence(timeout: 10))
        sleep(1)
        snap(offline, "\(prefix)-offline-home")
        offline.dragUp(0.6)
        snap(offline, "\(prefix)-offline-home-rails")
        offline.tab(.search).tap()
        let offlineField = offline.searchFields.firstMatch
        XCTAssertTrue(offlineField.waitForExistence(timeout: 5))
        offlineField.tap()
        offlineField.typeText("Hades\n")
        XCTAssertTrue(offline.buttons["stateView.retry"].waitForExistence(timeout: 5))
        snap(offline, "\(prefix)-offline-search")
        offline.tab(.backlog).tap()
        XCTAssertTrue(offline.buttons["backlog.playing.1877"].waitForExistence(timeout: 5))
        offline.buttons["backlog.playing.1877"].tap()
        XCTAssertTrue(offline.buttons["detail.statusMenu"].waitForExistence(timeout: 5))
        sleep(1)
        snap(offline, "\(prefix)-offline-detail")
        offline.tab(.home).tap()
        LinkImportUITests.openLinkImport(offline)
        LinkImportUITests.submit(LinkImportUITests.youTubeLink, in: offline)
        sleep(2)
        snap(offline, "\(prefix)-offline-link-import")
    }

    /// M3: link import (form, match, candidates), the badge reveal and gallery, and a deep link.
    @MainActor
    private func m3Tour(prefix: String, appearance: UITestApp.Appearance, extra: [String] = []) {
        let app = UITestApp.launch(appearance: appearance, seed: .empty, extraArguments: ["-badgeReveals"] + extra)
        LinkImportUITests.openLinkImport(app)
        snap(app, "\(prefix)-link-form")
        LinkImportUITests.submit(LinkImportUITests.youTubeLink, in: app)
        XCTAssertTrue(app.staticTexts["addGame.match.title"].waitForExistence(timeout: 10))
        snap(app, "\(prefix)-link-match")
        let add = app.buttons["addGame.add"]
        add.scrollIntoView(in: app)
        add.tap()
        if app.staticTexts["badges.reveal.title"].waitForExistence(timeout: 10) {
            sleep(3)
            snap(app, "\(prefix)-badge-reveal")
            app.buttons["badges.reveal.seeAll"].tap()
            XCTAssertTrue(app.element("badges.screen").waitForExistence(timeout: 5))
            snap(app, "\(prefix)-badges")
        }
        DeepLinkUITests().openLink(app, "joylogue-swift://add?url=" + (LinkImportUITests.tikTokLink.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""))
        XCTAssertTrue(app.buttons["addGame.candidate.228525"].waitForExistence(timeout: 10))
        snap(app, "\(prefix)-link-candidates")
        DeepLinkUITests().openLink(app, "joylogue-swift://game/1942")
        XCTAssertTrue(app.element("detail.screen").waitForExistence(timeout: 10))
        sleep(1)
        snap(app, "\(prefix)-deeplink-detail")
    }

    /// Search with the network failing: offline error with Retry, banner, backlog still works.
    @MainActor
    func testOffline() {
        let app = UITestApp.launch(seed: .demo, extraArguments: ["-simulateOffline"])
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        app.tab(.search).tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Hades\n")
        XCTAssertTrue(app.buttons["stateView.retry"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.element("root.offlineBanner").exists)
        snap(app, "offline-search")
        app.tab(.backlog).tap()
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
        app.tab(.search).tap()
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
        app.tab(.backlog).tap()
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

        app.tab(.backlog).tap()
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
        app.buttons[UITestApp.label("Shelf", de: "Regal")].firstMatch.tap()
        snap(app, "\(prefix)-collection-shelf")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.tab(.search).tap()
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
        // Onboarding opens on the welcome step (M2).
        XCTAssertTrue(onboarding.buttons["onboarding.start"].waitForExistence(timeout: 10))
        onboarding.buttons["onboarding.start"].tap()
        XCTAssertTrue(onboarding.buttons["onboarding.platform.playstation"].waitForExistence(timeout: 5))
        onboarding.buttons["onboarding.platform.playstation"].tap()
        snap(onboarding, "\(prefix)-onboarding")
        onboarding.terminate()
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }

    /// A screenshot plus the accessibility hierarchy (`<name>.txt`, for the VoiceOver review).
    /// German runs (`UITEST_LANGUAGE=de`) prefix the names with "de-".
    @MainActor
    private func snap(_ app: XCUIApplication, _ name: String) {
        let name = UITestApp.isGerman ? "de-\(name)" : name
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = "\(name).txt"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
    }
}
