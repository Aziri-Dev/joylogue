import Foundation
import SwiftUI
import Testing
@testable import Joylogue

@MainActor
struct SettingsViewModelTests {
    private func makeViewModel(
        preferences: InMemoryPreferencesRepository = InMemoryPreferencesRepository(),
        library: SwiftDataLibraryRepository,
        appearance: AppAppearance = AppAppearance(preference: .dark),
        toasts: ToastCenter = ToastCenter()
    ) -> SettingsViewModelImpl {
        SettingsViewModelImpl(
            preferences: preferences,
            library: library,
            appearance: appearance,
            toasts: toasts,
            version: "1.0 (7)",
            device: DeviceInfo(model: "iPhone18,1", systemName: "iOS", systemVersion: "27.2"),
            locale: Locale(identifier: "de_DE")
        )
    }

    @Test func `toggling platforms saves them`() throws {
        let preferences = InMemoryPreferencesRepository(selectedPlatforms: [.pc])
        let viewModel = makeViewModel(preferences: preferences, library: try makeLibrary())
        viewModel.toggle(.xbox)
        viewModel.toggle(.pc)
        #expect(viewModel.selectedPlatforms == [.xbox])
        #expect(preferences.selectedPlatforms == [.xbox])
    }

    @Test func `appearance changes apply right away and persist`() throws {
        let preferences = InMemoryPreferencesRepository()
        let appearance = AppAppearance(preference: .dark)
        let viewModel = makeViewModel(preferences: preferences, library: try makeLibrary(), appearance: appearance)
        #expect(viewModel.appearance == .dark)
        #expect(appearance.colorScheme == .dark)
        viewModel.setAppearance(.light)
        #expect(preferences.appearance == .light)
        #expect(appearance.colorScheme == .light)
        viewModel.setAppearance(.system)
        #expect(appearance.colorScheme == nil, "System follows the device")
    }

    @Test func `a launch argument overrides the stored appearance`() {
        let appearance = AppAppearance(preference: .light, override: .dark)
        #expect(appearance.colorScheme == .dark)
    }

    @Test func `feedback mail carries the version and the device`() throws {
        let viewModel = makeViewModel(library: try makeLibrary())
        let components = try #require(URLComponents(url: viewModel.feedbackURL, resolvingAgainstBaseURL: false))
        #expect(components.scheme == "mailto")
        #expect(components.path == "support@joylogue.app")
        #expect(components.queryItems?.first { $0.name == "subject" }?.value == "Joylogue feedback")
        let body = try #require(components.queryItems?.first { $0.name == "body" }?.value)
        #expect(body.contains("Joylogue 1.0 (7)"))
        #expect(body.contains("iPhone18,1"))
        #expect(body.contains("iOS 27.2"))
        #expect(viewModel.languageName == "Deutsch")
    }

    @Test func `show tips again resets the tip store at the next launch`() throws {
        let preferences = InMemoryPreferencesRepository()
        let toasts = ToastCenter()
        let viewModel = makeViewModel(preferences: preferences, library: try makeLibrary(), toasts: toasts)
        viewModel.showTipsAgain()
        #expect(preferences.resetsTipsOnLaunch)
        #expect(toasts.current?.style == .success)
    }

    @Test func `reset demo data restores the twelve games and the Home state`() async throws {
        let library = try makeLibrary([BacklogEntry(game: PreviewFixtures.hades, status: .playing, addedAt: .now)])
        let preferences = InMemoryPreferencesRepository(
            tonightPickGameID: 25076,
            gettingStarted: GettingStartedProgress(hasSavedGame: true, hasPickedGame: true, isDismissed: true)
        )
        let viewModel = makeViewModel(preferences: preferences, library: library)
        let changes = library.changes()
        await viewModel.resetDemoData()
        let entries = try await library.entries()
        #expect(entries.count == 12)
        #expect(try await library.entry(gameID: 113112)?.status == .completed, "Hades is back to its demo state")
        #expect(preferences.tonightPickGameID == nil)
        #expect(preferences.gettingStarted == GettingStartedProgress())
        #expect(viewModel.haptic?.kind == .success)
        var iterator = changes.makeAsyncIterator()
        #expect(await iterator.next() == .reset)
    }
}

@MainActor
struct RatingManagerTests {
    private func makeManager(launches: Int, version: String = "1.0 (1)") throws -> (RatingManager, UserDefaults) {
        let suite = "test.review.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let manager = RatingManager(defaults: defaults, currentVersion: version)
        for _ in 0..<launches { manager.appDidLaunch() }
        return (manager, defaults)
    }

    @Test func `never prompts on the first launch`() throws {
        let (manager, _) = try makeManager(launches: 1)
        manager.gameCompletedAndRated()
        #expect(manager.pendingRequest == nil)
    }

    @Test func `prompts after a completed game is rated, once per version`() throws {
        let (manager, defaults) = try makeManager(launches: 2)
        manager.gameCompletedAndRated()
        let first = try #require(manager.pendingRequest)
        manager.gameCompletedAndRated()
        #expect(manager.pendingRequest == first, "Only once per version")
        let nextVersion = RatingManager(defaults: defaults, currentVersion: "1.1 (2)")
        nextVersion.appDidLaunch()
        nextVersion.gameCompletedAndRated()
        #expect(nextVersion.pendingRequest != nil)
    }

    @Test func `never prompts after an error in the same session`() throws {
        let (manager, _) = try makeManager(launches: 3)
        manager.recordError()
        manager.gameCompletedAndRated()
        #expect(manager.pendingRequest == nil)
        manager.appDidLaunch()
        manager.gameCompletedAndRated()
        #expect(manager.pendingRequest != nil, "A new session starts clean")
    }

    @Test func `never prompts when disabled (UI tests)`() throws {
        let (manager, _) = try makeManager(launches: 3)
        manager.isEnabled = false
        manager.gameCompletedAndRated()
        #expect(manager.pendingRequest == nil)
    }

    @Test func `rating a completed game asks the manager; rating another status doesn't`() async throws {
        let (manager, _) = try makeManager(launches: 2)
        let library = try makeLibrary([
            BacklogEntry(game: PreviewFixtures.hades, status: .completed, addedAt: .now),
            BacklogEntry(game: Game(id: 72, name: "Portal 2"), status: .playing, addedAt: .now),
        ])
        let playing = RatingViewModelImpl(library: library, toasts: ToastCenter(), gameID: 72, ratingManager: manager)
        await playing.load()
        playing.selection = Rating(4)
        #expect(await playing.save())
        #expect(manager.pendingRequest == nil)

        let completed = RatingViewModelImpl(library: library, toasts: ToastCenter(), gameID: PreviewFixtures.hades.id, ratingManager: manager)
        await completed.load()
        completed.selection = Rating(5)
        #expect(await completed.save())
        #expect(manager.pendingRequest != nil)
    }
}
