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

    @Test func `stores the pick, getting started and appearance`() throws {
        let suite = "test.preferences.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = UserDefaultsPreferencesRepository(defaults: defaults)
        #expect(preferences.tonightPickGameID == nil)
        #expect(preferences.appearance == .dark, "Dark is the default")
        #expect(preferences.gettingStarted == GettingStartedProgress())
        preferences.tonightPickGameID = 250616
        preferences.appearance = .light
        preferences.gettingStarted = GettingStartedProgress(hasSavedGame: true, hasPickedGame: false, isDismissed: true)
        let reloaded = UserDefaultsPreferencesRepository(defaults: defaults)
        #expect(reloaded.tonightPickGameID == 250616)
        #expect(reloaded.appearance == .light)
        #expect(reloaded.gettingStarted.hasSavedGame && reloaded.gettingStarted.isDismissed)
        reloaded.tonightPickGameID = nil
        #expect(preferences.tonightPickGameID == nil)
        reloaded.reset()
        #expect(preferences.appearance == .dark)
        #expect(!preferences.gettingStarted.isDismissed)
    }
}
