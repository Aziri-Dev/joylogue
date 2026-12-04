import Foundation
import Observation

/// The minimal M1 onboarding gate: pick platforms and continue, or skip. Either way it is
/// finished for good (plan §1.3 #25, §7 "once skipped, it never comes back").
@MainActor
protocol OnboardingViewModel: AnyObject, Observable {
    var selectedPlatforms: Set<PlatformPreference> { get }
    var canContinue: Bool { get }
    func toggle(_ platform: PlatformPreference)
    /// Saves the platforms and marks onboarding completed.
    func finish()
    /// Marks onboarding skipped (no platforms).
    func skip()
}

@MainActor
@Observable
final class OnboardingViewModelImpl: OnboardingViewModel {
    private(set) var selectedPlatforms: Set<PlatformPreference>
    @ObservationIgnored private let preferences: any PreferencesRepository

    init(preferences: any PreferencesRepository) {
        self.preferences = preferences
        selectedPlatforms = Set(preferences.selectedPlatforms)
    }

    var canContinue: Bool { !selectedPlatforms.isEmpty }

    func toggle(_ platform: PlatformPreference) {
        if selectedPlatforms.contains(platform) {
            selectedPlatforms.remove(platform)
        } else {
            selectedPlatforms.insert(platform)
        }
    }

    func finish() {
        guard canContinue else { return }
        preferences.selectedPlatforms = Array(selectedPlatforms)
        preferences.onboardingStatus = .completed
    }

    func skip() {
        preferences.selectedPlatforms = []
        preferences.onboardingStatus = .skipped
    }
}

@MainActor
@Observable
final class OnboardingViewModelPreview: OnboardingViewModel {
    var selectedPlatforms: Set<PlatformPreference>
    var canContinue: Bool { !selectedPlatforms.isEmpty }

    init(selectedPlatforms: Set<PlatformPreference> = []) {
        self.selectedPlatforms = selectedPlatforms
    }

    func toggle(_ platform: PlatformPreference) {
        if selectedPlatforms.contains(platform) { selectedPlatforms.remove(platform) } else { selectedPlatforms.insert(platform) }
    }
    func finish() {}
    func skip() {}
}
