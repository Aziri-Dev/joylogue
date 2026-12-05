import Foundation

/// How the onboarding gate ended. Once `completed` or `skipped`, it is never shown again.
nonisolated enum OnboardingStatus: String, Sendable, Equatable {
    case notStarted
    case completed
    case skipped

    var isFinished: Bool { self != .notStarted }
}

/// Settings → Appearance. Dark is the default (plan §3.1).
nonisolated enum AppearancePreference: String, CaseIterable, Sendable, Identifiable {
    case dark, system, light

    var id: String { rawValue }

    var label: LocalizedStringResource {
        switch self {
        case .dark: "Dark"
        case .system: "System"
        case .light: "Light"
        }
    }
}

/// The Getting Started checklist on Home (`components/getting-started.tsx`, without the social
/// "Find a friend" step). Steps stay checked once done; the card hides for good when both are
/// done or when it is dismissed.
nonisolated struct GettingStartedProgress: Equatable, Sendable {
    var hasSavedGame = false
    var hasPickedGame = false
    var isDismissed = false

    var isComplete: Bool { hasSavedGame && hasPickedGame }
}

/// Small settings that aren't relational (plan §2.3 `onboarding_state`, `widget_state`).
@MainActor
protocol PreferencesRepository: AnyObject {
    var onboardingStatus: OnboardingStatus { get set }
    var selectedPlatforms: [PlatformPreference] { get set }
    /// Tonight's Pick, kept across launches.
    var tonightPickGameID: Int? { get set }
    var gettingStarted: GettingStartedProgress { get set }
    var appearance: AppearancePreference { get set }
    /// Set by Settings → "Show tips again"; the TipKit store is reset at the next launch.
    var resetsTipsOnLaunch: Bool { get set }
    /// Earned badge tiers ("first-save:standard") and when. Only ever grows (never revoked).
    var badgeUnlocks: [String: Date] { get set }
    /// Cards shared so far ("Spread the Word").
    var shareCount: Int { get set }
    /// Clears every preference (`-resetStore`).
    func reset()
}

/// `PreferencesRepository` on `UserDefaults`.
@MainActor
final class UserDefaultsPreferencesRepository: PreferencesRepository {
    enum Keys {
        static let onboardingStatus = "onboarding.status"
        static let selectedPlatforms = "preferences.selectedPlatforms"
        static let tonightPick = "home.tonightPickGameID"
        static let gettingStartedSaved = "home.gettingStarted.saved"
        static let gettingStartedPicked = "home.gettingStarted.picked"
        static let gettingStartedDismissed = "home.gettingStarted.dismissed"
        static let appearance = "preferences.appearance"
        static let resetsTips = "tips.resetOnLaunch"
        static let badgeUnlocks = "badges.unlocks"
        static let shareCount = "badges.shareCount"

        static let all = [
            onboardingStatus, selectedPlatforms, tonightPick, gettingStartedSaved, gettingStartedPicked,
            gettingStartedDismissed, appearance, resetsTips, badgeUnlocks, shareCount,
        ]
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    var onboardingStatus: OnboardingStatus {
        get { defaults.string(forKey: Keys.onboardingStatus).flatMap(OnboardingStatus.init(rawValue:)) ?? .notStarted }
        set { defaults.set(newValue.rawValue, forKey: Keys.onboardingStatus) }
    }

    var selectedPlatforms: [PlatformPreference] {
        get { (defaults.stringArray(forKey: Keys.selectedPlatforms) ?? []).compactMap(PlatformPreference.init(rawValue:)) }
        set {
            // Keep the canonical order and drop duplicates.
            let ordered = PlatformPreference.allCases.filter(newValue.contains)
            defaults.set(ordered.map(\.rawValue), forKey: Keys.selectedPlatforms)
        }
    }

    var tonightPickGameID: Int? {
        get { defaults.object(forKey: Keys.tonightPick) as? Int }
        set { defaults.set(newValue, forKey: Keys.tonightPick) }
    }

    var gettingStarted: GettingStartedProgress {
        get {
            GettingStartedProgress(
                hasSavedGame: defaults.bool(forKey: Keys.gettingStartedSaved),
                hasPickedGame: defaults.bool(forKey: Keys.gettingStartedPicked),
                isDismissed: defaults.bool(forKey: Keys.gettingStartedDismissed)
            )
        }
        set {
            defaults.set(newValue.hasSavedGame, forKey: Keys.gettingStartedSaved)
            defaults.set(newValue.hasPickedGame, forKey: Keys.gettingStartedPicked)
            defaults.set(newValue.isDismissed, forKey: Keys.gettingStartedDismissed)
        }
    }

    var appearance: AppearancePreference {
        get { defaults.string(forKey: Keys.appearance).flatMap(AppearancePreference.init(rawValue:)) ?? .dark }
        set { defaults.set(newValue.rawValue, forKey: Keys.appearance) }
    }

    var resetsTipsOnLaunch: Bool {
        get { defaults.bool(forKey: Keys.resetsTips) }
        set { defaults.set(newValue, forKey: Keys.resetsTips) }
    }

    var badgeUnlocks: [String: Date] {
        get { defaults.dictionary(forKey: Keys.badgeUnlocks) as? [String: Date] ?? [:] }
        set { defaults.set(newValue, forKey: Keys.badgeUnlocks) }
    }

    var shareCount: Int {
        get { defaults.integer(forKey: Keys.shareCount) }
        set { defaults.set(newValue, forKey: Keys.shareCount) }
    }

    func reset() {
        for key in Keys.all { defaults.removeObject(forKey: key) }
    }
}

/// In-memory preferences for previews and tests.
@MainActor
final class InMemoryPreferencesRepository: PreferencesRepository {
    var onboardingStatus: OnboardingStatus
    var selectedPlatforms: [PlatformPreference]
    var tonightPickGameID: Int?
    var gettingStarted: GettingStartedProgress
    var appearance: AppearancePreference = .dark
    var resetsTipsOnLaunch = false
    var badgeUnlocks: [String: Date] = [:]
    var shareCount = 0

    init(
        onboardingStatus: OnboardingStatus = .skipped,
        selectedPlatforms: [PlatformPreference] = [],
        tonightPickGameID: Int? = nil,
        gettingStarted: GettingStartedProgress = GettingStartedProgress()
    ) {
        self.onboardingStatus = onboardingStatus
        self.selectedPlatforms = selectedPlatforms
        self.tonightPickGameID = tonightPickGameID
        self.gettingStarted = gettingStarted
    }

    func reset() {
        onboardingStatus = .notStarted
        selectedPlatforms = []
        tonightPickGameID = nil
        gettingStarted = GettingStartedProgress()
        appearance = .dark
        resetsTipsOnLaunch = false
        badgeUnlocks = [:]
        shareCount = 0
    }
}
