import XCTest

/// Link import with stubbed titles (`Fixtures/link-metadata.json`) and search fixtures; the
/// network is never touched (plan §4 M3 acceptance, demo step 3).
nonisolated final class LinkImportUITests: XCTestCase {
    static let youTubeLink = "https://www.youtube.com/watch?v=91t0ha9x0AE"
    static let tikTokLink = "https://www.tiktok.com/@joylogue/video/7350000000000000000"

    /// A YouTube trailer link finds Hades; it is saved with "Saved from YouTube · Open original post".
    @MainActor
    func testYouTubeLinkFindsAndSavesTheGameWithItsSource() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty)
        Self.openLinkImport(app)
        Self.submit(Self.youTubeLink, in: app)

        let title = app.staticTexts["addGame.match.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "Hades")
        XCTAssertTrue(app.navigationBars["Game found"].exists)
        XCTAssertTrue(app.staticTexts["From YouTube"].exists)

        let add = app.buttons["addGame.add"]
        add.tap()
        XCTAssertTrue(waitUntil { add.label == "Hades is in your backlog" })
        XCTAssertFalse(add.isEnabled)

        app.buttons["addGame.details"].tap()
        let source = app.element("detail.source")
        XCTAssertTrue(source.waitForExistence(timeout: 10))
        XCTAssertTrue(source.label.contains("Saved from YouTube"), source.label)
        XCTAssertTrue(source.label.contains("Open original post"), source.label)
    }

    /// No exact title: the candidates list, a pick, and back to the list.
    @MainActor
    func testCandidatesCanBePickedAndSaved() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty)
        Self.openLinkImport(app)
        Self.submit(Self.tikTokLink, in: app)

        let candidate = app.buttons["addGame.candidate.228525"]
        XCTAssertTrue(candidate.waitForExistence(timeout: 10))
        XCTAssertTrue(app.navigationBars["Possible matches"].exists)
        candidate.tap()
        XCTAssertTrue(app.navigationBars["Confirm game"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["addGame.match.title"].label, "Hades II")
        app.buttons["addGame.add"].tap()
        XCTAssertTrue(waitUntil { app.buttons["addGame.add"].label == "Hades II is in your backlog" })

        app.buttons["addGame.back"].tap()
        XCTAssertTrue(app.buttons["addGame.candidate.228525"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["addGame.candidate.228525"].label.contains("In backlog"))
    }

    /// An invalid link stays on the form; a link without a title falls back to Search, which
    /// keeps the link for the game added there.
    @MainActor
    func testInvalidLinkAndSearchFallback() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty)
        Self.openLinkImport(app)
        Self.submit("not a link", in: app)
        XCTAssertTrue(app.element("addGame.error").waitForExistence(timeout: 5))

        let field = app.textFields["addGame.field"]
        field.tap()
        field.clearText()
        field.typeText("https://example.com/some-post\n")

        let banner = app.element("search.sourceBanner")
        XCTAssertTrue(banner.waitForExistence(timeout: 10))
        XCTAssertTrue(app.tabBars.firstMatch.buttons["Search"].isSelected)
        XCTAssertTrue(banner.label.contains("example.com") || app.staticTexts["Adding from example.com"].exists)

        let searchField = app.searchFields.firstMatch
        searchField.tap()
        searchField.typeText("Hades\n")
        let add = app.buttons["search.row.113112.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        XCTAssertTrue(waitUntil { !banner.exists }, "The link is used once")

        app.buttons["search.row.113112"].tap()
        let source = app.element("detail.source")
        XCTAssertTrue(source.waitForExistence(timeout: 10))
        XCTAssertTrue(source.label.contains("Saved from example.com"), source.label)
    }

    /// `joylogue-swift://add?url=…` opens link import and resolves the link right away.
    @MainActor
    func testAddDeepLinkResolvesTheLink() {
        continueAfterFailure = false
        let app = UITestApp.launch(seed: .empty)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        let encoded = Self.youTubeLink.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        DeepLinkUITests().openLink(app, "joylogue-swift://add?url=\(encoded)")
        XCTAssertTrue(app.staticTexts["addGame.match.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["addGame.match.title"].label, "Hades")

        // A second link replaces the screen that is showing.
        let tikTok = Self.tikTokLink.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        DeepLinkUITests().openLink(app, "joylogue-swift://add?url=\(tikTok)")
        XCTAssertTrue(app.buttons["addGame.candidate.228525"].waitForExistence(timeout: 10))
    }

    @MainActor
    static func openLinkImport(_ app: XCUIApplication) {
        let button = app.buttons["home.addLink"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.tap()
        XCTAssertTrue(app.textFields["addGame.field"].waitForExistence(timeout: 5))
    }

    /// Types `link` and submits it with Return (which also dismisses the keyboard).
    @MainActor
    static func submit(_ link: String, in app: XCUIApplication) {
        let field = app.textFields["addGame.field"]
        field.tap()
        field.typeText(link + "\n")
    }
}

extension XCUIElement {
    /// Deletes the text field's contents.
    @MainActor
    func clearText() {
        guard let value = value as? String, !value.isEmpty else { return }
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: value.count))
    }
}
