import Foundation
import Testing
@testable import Joylogue

struct PreferencesRepositoryTests {
    @Test func `stores onboarding and platforms in UserDefaults`() throws {
        let suite = "test.preferences.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = UserDefaultsPreferencesRepository(defaults: defaults)
        #expect(preferences.onboardingStatus == .notStarted)
        preferences.onboardingStatus = .skipped
        preferences.selectedPlatforms = [.pc, .playstation, .pc]
        let reloaded = UserDefaultsPreferencesRepository(defaults: defaults)
        #expect(reloaded.onboardingStatus == .skipped)
        #expect(reloaded.onboardingStatus.isFinished)
        #expect(reloaded.selectedPlatforms == [.playstation, .pc])
        reloaded.reset()
        #expect(preferences.onboardingStatus == .notStarted)
        #expect(preferences.selectedPlatforms.isEmpty)
    }
}
