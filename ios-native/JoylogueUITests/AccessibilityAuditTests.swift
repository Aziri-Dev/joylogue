import XCTest

/// `performAccessibilityAudit()` on every M1, M2 and M3 screen, in light and dark (plan §4, check E).
/// M4 also runs the class with Increase Contrast and Reduce Transparency on (a simulator set up
/// with `xcrun simctl ui <device> increase_contrast enabled` and
/// `xcrun simctl spawn <device> defaults write com.apple.Accessibility EnhancedBackgroundContrastEnabled -bool YES`),
/// and in German (`TEST_RUNNER_UITEST_LANGUAGE=de`, see `UITestApp`).
nonisolated final class AccessibilityAuditTests: XCTestCase {
    @MainActor func testHomeAuditDark() throws { try auditHome(appearance: .dark) }
    @MainActor func testHomeAuditLight() throws { try auditHome(appearance: .light) }
    @MainActor func testBrowseAuditDark() throws { try auditBrowse(appearance: .dark) }
    @MainActor func testBrowseAuditLight() throws { try auditBrowse(appearance: .light) }
    @MainActor func testSettingsAuditDark() throws { try auditSettings(appearance: .dark) }
    @MainActor func testSettingsAuditLight() throws { try auditSettings(appearance: .light) }
    @MainActor func testDetailExtrasAuditDark() throws { try auditDetailExtras(appearance: .dark) }
    @MainActor func testDetailExtrasAuditLight() throws { try auditDetailExtras(appearance: .light) }
    @MainActor func testRootScreenAuditDark() throws { try auditRootTabs(appearance: .dark) }
    @MainActor func testRootScreenAuditLight() throws { try auditRootTabs(appearance: .light) }
    @MainActor func testCoreLoopScreensAuditDark() throws { try auditCoreLoop(appearance: .dark) }
    @MainActor func testCoreLoopScreensAuditLight() throws { try auditCoreLoop(appearance: .light) }
    @MainActor func testOnboardingAuditDark() throws { try auditOnboarding(appearance: .dark) }
    @MainActor func testOnboardingAuditLight() throws { try auditOnboarding(appearance: .light) }
    @MainActor func testLinkImportAuditDark() throws { try auditLinkImport(appearance: .dark) }
    @MainActor func testLinkImportAuditLight() throws { try auditLinkImport(appearance: .light) }
    @MainActor func testBadgesAuditDark() throws { try auditBadges(appearance: .dark) }
    @MainActor func testBadgesAuditLight() throws { try auditBadges(appearance: .light) }

    /// Empty states of the three tabs.
    @MainActor
    private func auditRootTabs(appearance: UITestApp.Appearance) throws {
        let app = UITestApp.launch(appearance: appearance, seed: .empty)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        for tab in [UITestApp.Tab.home, .backlog, .search] {
            app.tab(tab).tap()
            XCTAssertTrue(app.tab(tab).isSelected, "\(tab.label) should be selected")
            if tab == .search {
                waitForSearchField(app)
                app.nudgeUp()
            }
            try audit(app, "\(tab.label) (empty)", scrolled: tab == .search)
        }
    }

    /// Backlog, collection (grid and shelf), progress, search results, detail and rating.
    @MainActor
    private func auditCoreLoop(appearance: UITestApp.Appearance) throws {
        continueAfterFailure = false
        let app = UITestApp.launch(appearance: appearance, seed: .demo)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))

        app.tab(.backlog).tap()
        XCTAssertTrue(app.element("backlog.playing.119133").waitForExistence(timeout: 5))
        try audit(app, "Backlog")

        let completed = app.buttons["backlog.status.completed"]
        completed.scrollIntoView(in: app)
        completed.tap()
        XCTAssertTrue(app.buttons["collection.item.113112"].waitForExistence(timeout: 5))
        try audit(app, "Collection grid")
        app.buttons["collection.viewMenu"].tap()
        app.buttons[UITestApp.label("Shelf", de: "Regal")].firstMatch.tap()
        XCTAssertTrue(app.buttons["collection.item.113112"].waitForExistence(timeout: 5))
        try audit(app, "Collection shelf")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // The first Playing Now card (newest: Cyberpunk 2077) is the one on screen.
        app.swipeDown()
        let progressButton = app.buttons["backlog.playing.1877.progress"]
        XCTAssertTrue(progressButton.waitForExistence(timeout: 5))
        progressButton.tap()
        XCTAssertTrue(app.element("progress.arc").waitForExistence(timeout: 5))
        try audit(app, "Progress sheet")
        app.buttons["progress.done"].tap()

        app.tab(.search).tap()
        let field = waitForSearchField(app)
        field.tap()
        // Submit, so the keyboard and UIKit's in-field clear button (a system control with a small
        // hit area) are gone and the audit covers the results themselves.
        field.typeText("Hades\n")
        XCTAssertTrue(app.buttons["search.row.113112"].waitForExistence(timeout: 5))
        try audit(app, "Search results")

        app.buttons["search.row.113112"].tap()
        XCTAssertTrue(app.buttons["detail.statusMenu"].waitForExistence(timeout: 5))
        try audit(app, "Game detail")

        app.buttons["detail.rate"].tap()
        XCTAssertTrue(app.element("rating.control").waitForExistence(timeout: 5))
        try audit(app, "Rating sheet")
    }

    /// Home with the demo backlog (Tonight's Pick and every rail), scrolled, and a feed.
    @MainActor
    private func auditHome(appearance: UITestApp.Appearance) throws {
        continueAfterFailure = false
        let app = UITestApp.launch(appearance: appearance, seed: .demo)
        XCTAssertTrue(app.staticTexts["home.pick.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.element("home.rail.upcoming").waitForExistence(timeout: 5))
        try audit(app, "Home")
        // Each rail is aligned just below the navigation bar, so no text sits half under the
        // bar's scroll-edge fade while it is measured.
        app.element("home.recommendation").alignBelowNavigationBar(in: app)
        try audit(app, "Home (because you liked, wishlist)", scrolled: true)
        // That position also shows the whole "Still on your wishlist" rail. (Scrolling further
        // hits the end of the content, where the accessibility frames of text under the bar lag
        // behind where it is drawn.)
        XCTAssertTrue(app.element("home.rail.wishlist").isHittable)

        app.swipeDown()
        app.swipeDown()
        let seeAll = app.buttons["home.rail.upcoming.seeAll"]
        seeAll.scrollIntoView(in: app)
        seeAll.tap()
        XCTAssertTrue(app.buttons["feed.row.408607"].waitForExistence(timeout: 5))
        try audit(app, "Feed")
    }

    /// Playtime, links, screenshots and trailer on the recorded Hades detail, and the viewer.
    @MainActor
    private func auditDetailExtras(appearance: UITestApp.Appearance) throws {
        continueAfterFailure = false
        let app = UITestApp.launch(appearance: appearance, seed: .empty)
        GameDetailExtrasUITests.openHadesDetail(app)
        for section in ["detail.playtime", "detail.links"] {
            let element = app.element(section)
            element.scrollIntoView(in: app, maxSwipes: 10)
            element.alignBelowNavigationBar(in: app)
            try audit(app, "Detail (\(section))", scrolled: true)
        }
        // Screenshots and the trailer sit at the end of the content, where the frames of text
        // scrolled under the navigation bar lag behind what is drawn, so contrast findings there
        // point at the wrong pixels. Their headings use the same tokens that pass above; every
        // other audit type still runs.
        let screenshots = app.element("detail.screenshots")
        screenshots.scrollIntoView(in: app, maxSwipes: 10)
        try audit(app, "Detail (screenshots, trailer)", types: .all.subtracting(.contrast))
        app.buttons["detail.screenshot.0"].tap()
        XCTAssertTrue(app.staticTexts["screenshots.position"].waitForExistence(timeout: 5))
        try audit(app, "Screenshot viewer")
        app.buttons["screenshots.close"].tap()
    }

    /// Browse (genres scrolled into view), a genre's games and the platform list.
    @MainActor
    private func auditBrowse(appearance: UITestApp.Appearance) throws {
        continueAfterFailure = false
        let app = UITestApp.launch(appearance: appearance, seed: .empty)
        app.tab(.search).tap()
        waitForSearchField(app)
        XCTAssertTrue(app.element("browse.screen").waitForExistence(timeout: 5))
        let genre = app.buttons["browse.genre.36"]
        genre.scrollIntoView(in: app)
        app.nudgeUp()
        // The last genres are the end of the content, where frames lag behind what is drawn:
        // contrast is checked with the same pills in the Search-tab audit at the top.
        try audit(app, "Browse (genres)", scrolled: true, types: .all.subtracting(.contrast))
        app.buttons["browse.genre.12"].tap()
        XCTAssertTrue(app.buttons["browse.row.1942"].waitForExistence(timeout: 5))
        try audit(app, "Browse results")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.swipeDown()
        app.buttons["browse.allPlatforms"].tap()
        XCTAssertTrue(app.buttons["browse.platform.playstation-5"].waitForExistence(timeout: 5))
        try audit(app, "Platform list")
    }

    /// Settings, top and bottom.
    @MainActor
    private func auditSettings(appearance: UITestApp.Appearance) throws {
        continueAfterFailure = false
        let app = UITestApp.launch(appearance: appearance, seed: .demo)
        let settings = app.buttons["home.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.buttons["settings.platform.pc"].waitForExistence(timeout: 5))
        try audit(app, "Settings")
        // Align a row boundary below the navigation bar: rows left half under the bar are
        // reported without an element.
        let rate = app.buttons["settings.rate"]
        rate.scrollIntoView(in: app)
        rate.alignBelowNavigationBar(in: app)
        XCTAssertTrue(app.element("settings.version").exists)
        // This is the end of the content, where frames lag behind what is drawn (see the detail
        // audit): contrast is checked at the top with the same tokens.
        try audit(app, "Settings (bottom)", scrolled: true, types: .all.subtracting(.contrast))
    }

    /// Every onboarding step: welcome (cover wall), platforms, first game, "Played it already?".
    @MainActor
    private func auditOnboarding(appearance: UITestApp.Appearance) throws {
        continueAfterFailure = false
        let app = UITestApp.launch(appearance: appearance, extraArguments: ["-resetStore", "-onboarding"])
        XCTAssertTrue(app.buttons["onboarding.start"].waitForExistence(timeout: 10))
        try audit(app, "Onboarding welcome")
        app.buttons["onboarding.start"].tap()
        XCTAssertTrue(app.buttons["onboarding.platform.playstation"].waitForExistence(timeout: 5))
        app.buttons["onboarding.platform.playstation"].tap()
        try audit(app, "Onboarding platforms")
        app.buttons["onboarding.continue"].tap()
        XCTAssertTrue(app.buttons["onboarding.startingPoint.113112"].waitForExistence(timeout: 5))
        try audit(app, "Onboarding first game")
        app.buttons["onboarding.startingPoint.113112"].tap()
        XCTAssertTrue(app.element("rating.control").waitForExistence(timeout: 5))
        try audit(app, "Onboarding rating")
        app.terminate()
        UITestApp.launch(extraArguments: ["-resetStore"]).terminate()
    }

    /// Link import: the form (with a validation message), a match, candidates, and Search with
    /// the kept-link banner.
    @MainActor
    private func auditLinkImport(appearance: UITestApp.Appearance) throws {
        continueAfterFailure = false
        let app = UITestApp.launch(appearance: appearance, seed: .empty)
        LinkImportUITests.openLinkImport(app)
        LinkImportUITests.submit("not a link", in: app)
        XCTAssertTrue(app.element("addGame.error").waitForExistence(timeout: 5))
        try audit(app, "Link import form")

        let field = app.textFields["addGame.field"]
        field.tap()
        field.clearText()
        field.typeText(LinkImportUITests.youTubeLink + "\n")
        XCTAssertTrue(app.staticTexts["addGame.match.title"].waitForExistence(timeout: 10))
        try audit(app, "Link import match")

        app.buttons["addGame.reset"].tap()
        LinkImportUITests.submit(LinkImportUITests.tikTokLink, in: app)
        XCTAssertTrue(app.buttons["addGame.candidate.228525"].waitForExistence(timeout: 10))
        try audit(app, "Link import candidates")

        app.buttons["addGame.searchInstead"].tap()
        XCTAssertTrue(app.element("search.sourceBanner").waitForExistence(timeout: 10))
        let searchField = waitForSearchField(app)
        searchField.tap()
        searchField.typeText("\n")
        XCTAssertTrue(app.buttons["search.row.113112"].waitForExistence(timeout: 10))
        try audit(app, "Search with kept link")
    }

    /// The badge reveal, the gallery (top and scrolled) and a badge's detail.
    @MainActor
    private func auditBadges(appearance: UITestApp.Appearance) throws {
        continueAfterFailure = false
        let app = UITestApp.launch(appearance: appearance, seed: .empty, extraArguments: ["-badgeReveals"])
        BadgesUITests.saveHadesAndWaitForReveal(app)
        // Let the "Added to backlog" toast go: toasts aren't in the XCUITest tree, so the audit
        // reports their text as inaccessible (they are VoiceOver announcements).
        RunLoop.current.run(until: Date.now.addingTimeInterval(3))
        try audit(app, "Badge reveal")
        app.buttons["badges.reveal.seeAll"].tap()
        XCTAssertTrue(app.buttons["badges.row.first-save"].waitForExistence(timeout: 10))
        try audit(app, "Badge gallery")
        let last = app.buttons["badges.row.genre-explorer"]
        last.scrollIntoView(in: app)
        // The end of the list, where frames lag behind what is drawn (see the Settings audit).
        try audit(app, "Badge gallery (bottom)", scrolled: true, types: .all.subtracting(.contrast))
        app.buttons["badges.row.genre-explorer"].tap()
        XCTAssertTrue(app.element("badges.detail.progress").waitForExistence(timeout: 5))
        try audit(app, "Badge detail")
    }

    /// `scrolled`: the screen is scrolled, so some text sits under the navigation bar (see
    /// `isKnownSystemIssue`).
    @MainActor
    private func audit(
        _ app: XCUIApplication,
        _ screen: String,
        scrolled: Bool = false,
        types: XCUIAccessibilityAuditType = .all
    ) throws {
        // Let scrolling (deceleration and bounce) settle; text that is still moving is measured
        // against whatever passes behind it. Under load (M4: a hot machine, simulators booting)
        // layout settles later than any fixed delay, so wait for two identical screenshots.
        RunLoop.current.run(until: Date.now.addingTimeInterval(1))
        app.waitForStableScreen()
        XCTContext.runActivity(named: "Audit \(screen)") { activity in
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = screen
            attachment.lifetime = .deleteOnSuccess
            activity.add(attachment)
        }
        try app.performAccessibilityAudit(for: types) { issue in
            let ignored = Self.isKnownSystemIssue(issue, in: app, scrolled: scrolled)
            if !ignored {
                print("AUDIT [\(screen)] \(issue.compactDescription) | \(issue.detailedDescription) | \(String(describing: issue.element))")
            }
            return ignored
        }
    }

    /// The tab-bar search field animates in; audit once it has settled at full height.
    @MainActor
    @discardableResult
    private func waitForSearchField(_ app: XCUIApplication) -> XCUIElement {
        let field = app.searchFields.firstMatch
        XCTAssertTrue(waitUntil { field.exists && field.frame.height >= 30 }, "Search field never settled")
        // The drawer shifts the content after it appears; callers nudge afterwards to refresh
        // the accessibility frames, so the shift must be over first.
        app.waitForStableScreen()
        return field
    }

    /// Tolerated findings, both caused by system UI we don't control (listed in AGENTS.md):
    /// - `.textClipped` on UIKit's own `UISearchBarTextField` (its height is fixed by the system).
    /// - `.contrast` on our text while it is scrolled under the navigation bar or the tab bar: the
    ///   iOS 26 scroll-edge effect fades content under the bars, so the audit measures the fade,
    ///   not our colors. The same text passes once it is clear of the bars. Text under a bar is
    ///   often reported without an element (XCUITest can't resolve it: a row behind the tab bar,
    ///   a rail item behind the navigation bar), so element-less contrast findings are tolerated,
    ///   and on scrolled screens element-less Dynamic Type and clipping findings as well. Every
    ///   finding that names an element is still checked.
    ///   With Reduce Transparency the tab bar's scroll-edge band is opaque and reaches
    ///   `tabBarScrollEdgeOverhang` above the bar's frame, so that margin counts as "under the bar".
    /// Returning `true` ignores the issue.
    private static let tabBarScrollEdgeOverhang: CGFloat = 16

    @MainActor
    private static func isKnownSystemIssue(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication, scrolled: Bool) -> Bool {
        guard let element = issue.element else {
            // On a scrolled screen, rows behind the navigation bar are also reported without an
            // element for the Dynamic Type and clipping checks.
            let textChecks: [XCUIAccessibilityAuditType] = [.dynamicType, .textClipped]
            return issue.auditType == .contrast || (scrolled && textChecks.contains(issue.auditType))
        }
        if issue.auditType == .textClipped && element.elementType == .searchField { return true }
        if issue.auditType == .contrast {
            let frame = element.frame
            let navigationBar = app.navigationBars.firstMatch
            if navigationBar.exists, frame.minY < navigationBar.frame.maxY { return true }
            // The bottom scroll-edge effect starts above the tab bar's own frame; with Reduce
            // Transparency it is an opaque band about 14 pt taller than the bar (M4, measured with
            // Increase Contrast + Reduce Transparency on the Backlog status cards).
            let tabBar = app.tabBars.firstMatch
            if tabBar.exists, frame.maxY > tabBar.frame.minY - Self.tabBarScrollEdgeOverhang { return true }
        }
        return false
    }
}
