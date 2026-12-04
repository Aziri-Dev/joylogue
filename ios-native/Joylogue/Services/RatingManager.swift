import Foundation
import Observation

/// The App Store review prompt policy (plan §2.6, §7). One of the allowed singletons
/// (AGENTS.md §9). It only decides *when*; `RootView` calls SwiftUI's `requestReview` when
/// `pendingRequest` changes.
///
/// Prompts after a game is completed **and** rated, but never on the first launch, never in a
/// session that showed an error, at most once per app version, and never under UI tests.
@MainActor
@Observable
final class RatingManager {
    static let shared = RatingManager(defaults: .standard)

    enum Keys {
        static let launchCount = "review.launchCount"
        static let lastPromptedVersion = "review.lastPromptedVersion"
    }

    /// Changes each time the app should ask for a review.
    private(set) var pendingRequest: UUID?
    /// Off under `-uiTesting`, so no system dialog interrupts a test.
    var isEnabled = true

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let currentVersion: String
    @ObservationIgnored private var hadErrorThisSession = false

    init(defaults: UserDefaults, currentVersion: String = RatingManager.bundleVersion) {
        self.defaults = defaults
        self.currentVersion = currentVersion
    }

    static var bundleVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var launchCount: Int { defaults.integer(forKey: Keys.launchCount) }

    /// Call once per launch.
    func appDidLaunch() {
        defaults.set(launchCount + 1, forKey: Keys.launchCount)
        hadErrorThisSession = false
    }

    /// Any error shown to the user (failure toasts) blocks the prompt for this session.
    func recordError() {
        hadErrorThisSession = true
    }

    var isEligible: Bool {
        isEnabled
            && launchCount > 1
            && !hadErrorThisSession
            && defaults.string(forKey: Keys.lastPromptedVersion) != currentVersion
    }

    /// A completed game was just rated: a happy moment.
    func gameCompletedAndRated() {
        guard isEligible else { return }
        defaults.set(currentVersion, forKey: Keys.lastPromptedVersion)
        pendingRequest = UUID()
    }
}
