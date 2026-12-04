import XCTest

enum UITestApp {
    enum Appearance: String {
        case light, dark
    }

    enum Seed: String {
        case empty, demo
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
            // Deterministic language and number formatting ("4.5", not "4,5").
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
        ] + extraArguments
        app.launch()
        return app
    }
}

extension XCUIElement {
    /// Any element with this identifier, whatever its type.
    @MainActor
    func element(_ identifier: String) -> XCUIElement {
        descendants(matching: .any)[identifier].firstMatch
    }

    /// Swipes up inside `container` until `self` is hittable.
    @MainActor
    func scrollIntoView(in container: XCUIElement, maxSwipes: Int = 6) {
        var swipes = 0
        while !(exists && isHittable), swipes < maxSwipes {
            container.swipeUp(velocity: .slow)
            swipes += 1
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
