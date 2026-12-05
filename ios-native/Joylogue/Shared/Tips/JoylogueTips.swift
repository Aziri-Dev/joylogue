import SwiftUI
import TipKit

/// Feature discovery with TipKit (plan §1.3 #33, §2.6). Configured once at launch
/// (`JoylogueTips.configure`); hidden under `-uiTesting`; Settings → "Show tips again" resets the
/// store at the next launch.
enum JoylogueTips {
    /// Call once before the first view appears.
    @MainActor
    static func configure(isUITesting: Bool, preferences: any PreferencesRepository) {
        if preferences.resetsTipsOnLaunch {
            // `resetDatastore()` only works before `configure()`.
            try? Tips.resetDatastore()
            preferences.resetsTipsOnLaunch = false
        }
        if isUITesting { Tips.hideAllTipsForTesting() }
        try? Tips.configure([.displayFrequency(.immediate)])
    }
}

/// Shown on Tonight's Pick's Shuffle button until it is used, and only once onboarding is over
/// (Home sits under the onboarding cover, and its popover would show on top of it).
struct ShuffleTip: Tip {
    @Parameter
    static var isOnboardingFinished: Bool = false

    var rules: [Rule] {
        #Rule(Self.$isOnboardingFinished) { $0 }
    }

    var title: Text { Text("Not feeling it?") }
    var message: Text? { Text("Shuffle to cycle through your Want to play games.") }
    var image: Image? { Image(systemName: "shuffle") }
}

/// Shown on Home's "Add from a link" button until link import is opened, once onboarding is over.
struct PasteLinkTip: Tip {
    var rules: [Rule] {
        #Rule(ShuffleTip.$isOnboardingFinished) { $0 }
    }

    var title: Text { Text("Found a game online?") }
    var message: Text? { Text("Paste a YouTube, TikTok or store link and Joylogue finds the game for you.") }
    var image: Image? { Image(systemName: "link.badge.plus") }
}

/// Shown on a status collection: covers have a context menu for changing the status.
struct StatusMenuTip: Tip {
    var title: Text { Text("Change status faster") }
    var message: Text? { Text("Touch and hold a cover to change its status.") }
    var image: Image? { Image(systemName: "hand.tap") }
}

extension EnvironmentValues {
    /// Whether the screen showing popover tips is the frontmost one. A popover tip still presented
    /// under a pushed screen (a deep link, link import) blocks every later presentation there,
    /// such as the share sheet (M4 live check). `RootView` turns it off for Home while anything
    /// covers it.
    @Entry var showsPopoverTips = true
}

extension View {
    /// `popoverTip(tip)` while `isShown`; otherwise the modifier is removed, which dismisses a
    /// presented popover without invalidating the tip (it returns when the screen does).
    /// (`popoverTip(nil)` didn't dismiss an already presented popover.)
    @ViewBuilder
    func jlPopoverTip(_ tip: some Tip, isShown: Bool) -> some View {
        if isShown {
            popoverTip(tip)
        } else {
            self
        }
    }
}
