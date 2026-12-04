import Foundation

/// How the onboarding gate ended. Once `completed` or `skipped`, it is never shown again.
nonisolated enum OnboardingStatus: String, Sendable, Equatable {
    case notStarted
    case completed
    case skipped

    var isFinished: Bool { self != .notStarted }
}

/// Small settings that aren't relational (plan §2.3 `onboarding_state`).
@MainActor
protocol PreferencesRepository: AnyObject {
    var onboardingStatus: OnboardingStatus { get set }
    var selectedPlatforms: [PlatformPreference] { get set }
    /// Clears every preference (`-resetStore`, Settings → Reset demo data).
    func reset()
}

/// `PreferencesRepository` on `UserDefaults`.
@MainActor
final class UserDefaultsPreferencesRepository: PreferencesRepository {
    enum Keys {
        static let onboardingStatus = "onboarding.status"
        static let selectedPlatforms = "preferences.selectedPlatforms"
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

    func reset() {
        defaults.removeObject(forKey: Keys.onboardingStatus)
        defaults.removeObject(forKey: Keys.selectedPlatforms)
    }
}

/// In-memory preferences for previews and tests.
@MainActor
final class InMemoryPreferencesRepository: PreferencesRepository {
    var onboardingStatus: OnboardingStatus
    var selectedPlatforms: [PlatformPreference]

    init(onboardingStatus: OnboardingStatus = .skipped, selectedPlatforms: [PlatformPreference] = []) {
        self.onboardingStatus = onboardingStatus
        self.selectedPlatforms = selectedPlatforms
    }

    func reset() {
        onboardingStatus = .notStarted
        selectedPlatforms = []
    }
}
