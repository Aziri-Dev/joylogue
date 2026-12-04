import XCTest

enum UITestApp {
    enum Appearance: String {
        case light, dark
    }

    /// Launches the app with stubbed networking, as every UI test must (plan §6).
    @MainActor
    static func launch(appearance: Appearance = .dark) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-stubNetwork", "-appearance", appearance.rawValue]
        app.launch()
        return app
    }
}
