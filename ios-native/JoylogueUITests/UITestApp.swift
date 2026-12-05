import XCTest

enum UITestApp {
    enum Appearance: String {
        case light, dark
    }

    enum Seed: String {
        case empty, demo
    }

    /// Opt-in run variants (M4), read from the test runner's environment so whole classes can run
    /// in German or at AX5 without code changes (`xcodebuild` forwards `TEST_RUNNER_`-prefixed
    /// variables):
    /// - `UITEST_LANGUAGE=de` launches with `-AppleLanguages (de) -AppleLocale de_DE`.
    /// - `UITEST_CONTENT_SIZE=AX5` launches at the largest accessibility text size.
    nonisolated static var language: String {
        ProcessInfo.processInfo.environment["UITEST_LANGUAGE"] == "de" ? "de" : "en"
    }

    nonisolated static var isGerman: Bool { language == "de" }

    /// `english`, or `german` when the run is in German (tab titles and menu items, which have no
    /// identifiers).
    nonisolated static func label(_ english: String, de german: String) -> String {
        isGerman ? german : english
    }

    static let ax5Arguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    private static var variantArguments: [String] {
        var arguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", isGerman ? "de_DE" : "en_US"]
        if ProcessInfo.processInfo.environment["UITEST_CONTENT_SIZE"] == "AX5" { arguments += ax5Arguments }
        return arguments
    }

    /// Launches the app as every UI test must (plan §6): `-uiTesting` (fresh in-memory store),
    /// stubbed network, no animations, a seed and an appearance.
    @MainActor
    @discardableResult
    static func launch(
        appearance: Appearance = .dark,
        seed: Seed = .empty,
        extraArguments: [String] = []
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-uiTesting", "-stubNetwork", "-disableAnimations",
            "-seed", seed.rawValue,
            "-appearance", appearance.rawValue,
        ]
            // Deterministic language and number formatting ("4.5", not "4,5") unless a German run
            // asks for "de".
            + variantArguments
            + extraArguments
        app.launch()
        return app
    }

    /// Tab titles (Search is "Suchen" in German).
    enum Tab {
        case home, backlog, search

        var label: String {
            switch self {
            case .home: "Home"
            case .backlog: "Backlog"
            case .search: UITestApp.label("Search", de: "Suchen")
            }
        }
    }
}

extension XCUIApplication {
    /// A tab-bar button, by its (localized) title.
    @MainActor
    func tab(_ tab: UITestApp.Tab) -> XCUIElement {
        tabBars.firstMatch.buttons[tab.label]
    }
}

extension XCUIElement {
    /// Any element with this identifier, whatever its type.
    @MainActor
    func element(_ identifier: String) -> XCUIElement {
        descendants(matching: .any)[identifier].firstMatch
    }

    /// Swipes up inside `container` until `self` is hittable. Ends with a short drag back down,
    /// held so there is no bounce: after a swipe bounces at the end of the content, SwiftUI's
    /// accessibility frames lag behind what is drawn until the next scroll.
    @MainActor
    func scrollIntoView(in container: XCUIElement, maxSwipes: Int = 6) {
        var swipes = 0
        while !(exists && isHittable), swipes < maxSwipes {
            container.swipeUp(velocity: .slow)
            swipes += 1
        }
        if swipes > 0 { container.nudgeDown() }
    }

    /// Drags the content up by `points` without momentum. On the Search tab the search drawer
    /// settles after the content is laid out and shifts it without refreshing its accessibility
    /// frames; a small scroll refreshes them.
    @MainActor
    func nudgeUp(_ points: CGFloat = 32) {
        let middle = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(forDuration: 0.1, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: -points)), withVelocity: .slow, thenHoldForDuration: 0.4)
    }

    /// Drags the content down by `points` without momentum (see `scrollIntoView`).
    @MainActor
    func nudgeDown(_ points: CGFloat = 24) {
        let middle = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(forDuration: 0.1, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: points)), withVelocity: .slow, thenHoldForDuration: 0.4)
    }
}

extension XCUIApplication {
    /// Waits until two screenshots taken `interval` apart are identical (layout, scrolling and
    /// transitions have settled), or `timeout` passes (e.g. the onboarding cover wall drifts).
    @MainActor
    func waitForStableScreen(timeout: TimeInterval = 6, interval: TimeInterval = 0.4) {
        let deadline = Date.now.addingTimeInterval(timeout)
        var previous = screenshot().pngRepresentation
        while Date.now < deadline {
            RunLoop.current.run(until: Date.now.addingTimeInterval(interval))
            let current = screenshot().pngRepresentation
            if current == previous { return }
            previous = current
        }
    }

    /// Scrolls the content up by about `fraction` of the screen height with a drag that holds at
    /// the end, so there is no momentum and no bounce (audits measure settled content).
    @MainActor
    func dragUp(_ fraction: CGFloat = 0.5) {
        let start = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        let end = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8 - fraction))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.4)
    }
}

extension XCUIElement {
    /// Drags the scroll content (without momentum) until this element's top sits just below the
    /// navigation bar, so no text is left half under the bar's scroll-edge effect.
    @MainActor
    func alignBelowNavigationBar(in app: XCUIApplication) {
        let barBottom = app.navigationBars.firstMatch.frame.maxY
        var previousY = CGFloat.nan
        for _ in 0..<3 where exists {
            let distance = frame.minY - barBottom - 8
            guard abs(distance) > 4 else { return }
            // It didn't move: the content can't scroll further. Step back from the edge so the
            // frames refresh (see `scrollIntoView`).
            if abs(frame.minY - previousY) < 2 {
                app.nudgeDown()
                return
            }
            previousY = frame.minY
            let window = app.windows.firstMatch.frame
            let startY = min(window.maxY - 120, max(barBottom + 40, frame.minY))
            let endY = startY - distance
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.midX, dy: startY))
            let end = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.midX, dy: max(endY, barBottom + 1)))
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.4)
        }
    }
}

extension XCTestCase {
    /// Polls `condition` on the main actor until it holds or `timeout` passes.
    @MainActor
    func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date.now.addingTimeInterval(timeout)
        while Date.now < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date.now.addingTimeInterval(0.1))
        }
        return condition()
    }
}
