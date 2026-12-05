import Foundation

/// Launch arguments understood by the app (plan §4 M1). See README "Launch arguments".
nonisolated struct LaunchArguments: Sendable, Equatable {
    enum Appearance: String, Sendable {
        case dark, light, system
    }

    enum Seed: String, Sendable {
        case empty, demo
    }

    /// `-uiTesting`: running under XCUITest. Implies a stubbed network and a fresh in-memory store.
    let isUITesting: Bool
    /// `-stubNetwork`: answer IGDB requests from bundled fixtures instead of the proxy.
    let stubNetwork: Bool
    /// `-simulateOffline`: every IGDB request fails as offline and the offline banner shows.
    let simulatesOffline: Bool
    /// `-appearance dark|light|system`: overrides the default (dark) appearance.
    let appearance: Appearance?
    /// `-designTokens`: show the design-token catalog instead of the app (debug builds only).
    let showsDesignTokens: Bool
    /// `-seed empty|demo`: replaces the library with nothing or the 12-game demo backlog.
    let seed: Seed?
    /// `-resetStore`: wipes the store and the preferences before launch.
    let resetsStore: Bool
    /// `-disableAnimations`: turns animations off (UI tests).
    let disablesAnimations: Bool
    /// `-onboarding`: under `-uiTesting`, show the onboarding gate (hidden by default in UI tests).
    let showsOnboardingInUITests: Bool
    /// `-badgeReveals`: under `-uiTesting`, reveal new badges (off by default so they don't
    /// cover other flows).
    let showsBadgeRevealsInUITests: Bool

    init(_ arguments: [String] = ProcessInfo.processInfo.arguments) {
        func value(after flag: String) -> String? {
            guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
            return arguments[index + 1]
        }
        isUITesting = arguments.contains("-uiTesting")
        stubNetwork = arguments.contains("-stubNetwork")
        simulatesOffline = arguments.contains("-simulateOffline")
        showsDesignTokens = arguments.contains("-designTokens")
        appearance = value(after: "-appearance").flatMap(Appearance.init(rawValue:))
        seed = value(after: "-seed").flatMap(Seed.init(rawValue:))
        resetsStore = arguments.contains("-resetStore")
        disablesAnimations = arguments.contains("-disableAnimations")
        showsOnboardingInUITests = arguments.contains("-onboarding")
        showsBadgeRevealsInUITests = arguments.contains("-badgeReveals")
    }

    var usesStubNetwork: Bool { isUITesting || stubNetwork }

    /// UI tests always start from a fresh in-memory store.
    var usesInMemoryStore: Bool { isUITesting }

    static let current = LaunchArguments()
}
