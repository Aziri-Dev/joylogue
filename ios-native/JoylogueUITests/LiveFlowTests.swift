import XCTest

/// Opt-in checks of the M3 flows against the real network (M4 live verification): link import
/// with a real YouTube trailer (oEmbed) and a real store page (`LPMetadataProvider`), both resolved
/// through the live `igdb` proxy, a share card with real cover art, and `simctl openurl`.
/// The regular UI tests use stubs only. Runs only when `LIVE_UI=1` reaches the test process:
/// `TEST_RUNNER_LIVE_UI=1 xcodebuild … -only-testing:JoylogueUITests/LiveFlowTests test`
/// Each step keeps a screenshot. The tests leave the on-disk store empty again.
nonisolated final class LiveFlowTests: XCTestCase {
    /// The demo's trailer (DEMO.md step 3): oEmbed title "Astro Bot - Announcement Trailer | PS5 Games".
    static let youTubeTrailer = "https://www.youtube.com/watch?v=wHMNQzLG_Jg"
    /// A store page without oEmbed: `LPMetadataProvider` reads "Balatro on Steam".
    static let steamPage = "https://store.steampowered.com/app/2379780/Balatro/"

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LIVE_UI"] == "1", "Set LIVE_UI=1 to run against the network")
    }

    override func tearDown() async throws {
        await MainActor.run {
            let reset = XCUIApplication()
            reset.launchArguments = ["-seed", "empty", "-resetStore"]
            reset.launch()
            reset.terminate()
        }
    }

    /// Real app (no `-uiTesting`, no stubs), past the onboarding gate.
    @MainActor
    static func launchLive(seed: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // `LIVE_EXTRA_ARGS` (space-separated) narrows down a difference to the stubbed tests.
        let diagnostic = ProcessInfo.processInfo.environment["LIVE_EXTRA_ARGS"]?.split(separator: " ").map(String.init) ?? []
        app.launchArguments = ["-resetStore", "-seed", seed, "-appearance", "dark",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + extra + diagnostic
        app.launch()
        let skip = app.buttons["onboarding.skip"]
        if skip.waitForExistence(timeout: 5) { skip.tap() }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        return app
    }

    /// Plan §4 M4 acceptance: without `-seed demo` (here a fresh on-disk store, the real app) Home
    /// and Backlog show their real empty states.
    @MainActor
    func testFreshInstallStartsEmpty() {
        let app = XCUIApplication()
        app.launchArguments = ["-resetStore", "-appearance", "dark", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let skip = app.buttons["onboarding.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10), "A fresh install shows onboarding")
        skip.tap()
        XCTAssertTrue(app.element("home.emptyState").waitForExistence(timeout: 10))
        snap(app, "live-fresh-home")
        app.tab(.backlog).tap()
        XCTAssertTrue(app.element("backlog.emptyState").waitForExistence(timeout: 5))
        snap(app, "live-fresh-backlog")
    }

    /// YouTube trailer → matched game → saved with its source; a Steam page → matched or candidates.
    @MainActor
    func testLiveLinkImport() {
        let app = Self.launchLive(seed: "empty")
        LinkImportUITests.openLinkImport(app)
        LinkImportUITests.submit(Self.youTubeTrailer, in: app)
        let title = app.staticTexts["addGame.match.title"]
        let candidates = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'addGame.candidate.'"))
        XCTAssertTrue(waitUntil(timeout: 30) { title.exists || candidates.count > 0 }, "The trailer resolves")
        snap(app, "live-youtube-result")
        XCTAssertEqual(title.label, "Astro Bot", "The trailer's title is matched exactly")
        let add = app.buttons["addGame.add"]
        add.scrollIntoView(in: app)
        add.tap()
        XCTAssertTrue(waitUntil(timeout: 10) { add.label.contains("in your backlog") })
        snap(app, "live-youtube-saved")
        // The real app reveals "First Save" and "Found in the Wild" after the first add from a
        // link (reveals are off only in UI-test mode); they queue one after the other.
        closeBadgeReveals(app)

        app.buttons["addGame.reset"].tap()
        LinkImportUITests.submit(Self.steamPage, in: app)
        XCTAssertTrue(waitUntil(timeout: 30) { title.exists || candidates.count > 0 }, "The store page resolves")
        sleep(1)
        snap(app, "live-steam-result")
        if title.exists {
            XCTAssertEqual(title.label, "Balatro")
        }

        // The saved trailer game shows its source on the detail.
        DeepLinkUITests().openLink(app, "joylogue-swift://game/303811")
        let source = app.element("detail.source")
        source.scrollIntoView(in: app, maxSwipes: 8)
        snap(app, "live-detail-source")
    }

    /// The game card with real cover art in the share sheet (and the list card from Settings).
    @MainActor
    func testLiveShareCard() {
        let app = Self.launchLive(seed: "demo")
        sleep(2)
        snap(app, "live-home")
        DeepLinkUITests().openLink(app, "joylogue-swift://game/119133")
        let share = app.buttons["detail.share"]
        XCTAssertTrue(share.waitForExistence(timeout: 30), "The card renders once the detail and cover load")
        sleep(2)
        snap(app, "live-detail")
        share.tap()
        snap(app, "live-share-game-card-tapped")
        SharingUITests.assertShareSheet(in: app, named: "live-share-game-card", timeout: 30)
        sleep(2)
        snap(app, "live-share-game-card-settled")
        SharingUITests.dismissShareSheet(in: app)

        DeepLinkUITests().openLink(app, "joylogue-swift://backlog/playing")
        let listShare = app.buttons["collection.share"]
        XCTAssertTrue(listShare.waitForExistence(timeout: 30))
        sleep(2)
        listShare.tap()
        SharingUITests.assertShareSheet(in: app, named: "live-share-playing-now")
        sleep(2)
        snap(app, "live-share-playing-now-settled")
    }

    /// Waits while the shell runs `xcrun simctl openurl booted "joylogue-swift://game/1942"`
    /// (see DEMO.md), confirms "Open in Joylogue?" and checks the detail it opens.
    @MainActor
    func testLiveSimctlOpenURL() {
        let app = Self.launchLive(seed: "demo")
        snap(app, "live-before-openurl")
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let open = springboard.buttons["Open"]
        let detail = app.element("detail.screen")
        XCTAssertTrue(waitUntil(timeout: 90) { open.exists || detail.exists }, "Run simctl openurl now")
        if open.exists {
            snap(springboard, "live-open-in-joylogue-prompt")
            open.tap()
        }
        XCTAssertTrue(detail.waitForExistence(timeout: 20))
        XCTAssertTrue(app.navigationBars["The Witcher 3: Wild Hunt"].waitForExistence(timeout: 20))
        sleep(2)
        snap(app, "live-openurl-detail")
    }

    /// Closes every queued badge reveal, keeping a screenshot of each.
    @MainActor
    private func closeBadgeReveals(_ app: XCUIApplication) {
        Self.closeBadgeReveals(app) { snap(app, "live-badge-reveal-\($0)") }
    }

    /// Closes every queued badge reveal (the real app queues them one after the other).
    @MainActor
    static func closeBadgeReveals(_ app: XCUIApplication, timeout: TimeInterval = 4, each: (Int) -> Void = { _ in }) {
        let done = app.buttons["badges.reveal.done"]
        var index = 0
        while done.waitForExistence(timeout: timeout), index < 4 {
            each(index)
            RunLoop.current.run(until: Date.now.addingTimeInterval(1.5))
            done.tap()
            _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: done)], timeout: 5)
            index += 1
        }
    }

    /// Closes a TipKit popover if one is showing (it would swallow the next tap).
    @MainActor
    static func dismissTip(_ app: XCUIApplication) {
        let close = app.buttons["Close"].firstMatch
        if close.exists { close.tap() }
    }

    @MainActor
    private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
