import Foundation

/// Launch arguments understood by the app. M1 adds `-seed`, `-resetStore` and
/// `-disableAnimations` (plan §4).
nonisolated struct LaunchArguments: Sendable, Equatable {
    enum Appearance: String, Sendable {
        case dark, light, system
    }

    /// `-uiTesting`: running under XCUITest. Implies a stubbed network.
    let isUITesting: Bool
    /// `-stubNetwork`: answer IGDB requests from bundled fixtures instead of the proxy.
    let stubNetwork: Bool
    /// `-appearance dark|light|system`: overrides the default (dark) appearance.
    let appearance: Appearance?
    /// `-designTokens`: show the design-token catalog instead of the app (debug builds only).
    let showsDesignTokens: Bool

    init(_ arguments: [String] = ProcessInfo.processInfo.arguments) {
        isUITesting = arguments.contains("-uiTesting")
        stubNetwork = arguments.contains("-stubNetwork")
        showsDesignTokens = arguments.contains("-designTokens")
        if let index = arguments.firstIndex(of: "-appearance"), arguments.indices.contains(index + 1) {
            appearance = Appearance(rawValue: arguments[index + 1])
        } else {
            appearance = nil
        }
    }

    var usesStubNetwork: Bool { isUITesting || stubNetwork }

    static let current = LaunchArguments()
}
