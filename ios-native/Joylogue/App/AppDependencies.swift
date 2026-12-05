import Foundation
import SwiftData

/// Composition root. Builds every service and repository once and hands them down.
///
/// - `-uiTesting` ⇒ fresh in-memory store, fixture network, a separate preferences suite.
/// - `-stubNetwork` ⇒ fixture network. `-simulateOffline` ⇒ every request fails as offline.
/// - `-seed empty|demo` ⇒ replaces the library before the first screen appears.
/// - `-resetStore` ⇒ wipes the on-disk store and the preferences first.
@MainActor
final class AppDependencies {
    static let uiTestingDefaultsSuite = "com.andyaziri.joylogue.uitesting"

    let launchArguments: LaunchArguments
    let igdb: any IGDBService
    let router: AppRouter
    let networkMonitor: NetworkMonitor
    let modelContainer: ModelContainer
    let library: any LibraryRepository
    let catalog: any GameCatalogRepository
    let linkResolver: any LinkResolver
    let preferences: any PreferencesRepository
    let toasts: ToastCenter
    let appearance: AppAppearance
    let ratingManager: RatingManager
    let shareCards: ShareCardRenderer
    let badges: BadgeCenter

    init(
        launchArguments: LaunchArguments,
        igdb: any IGDBService,
        linkMetadata: any LinkMetadataService = FixtureLinkMetadataService(bundle: .main),
        linkCache: any LinkResolutionCache = InMemoryLinkResolutionCache(),
        modelContainer: ModelContainer = ModelContainerFactory.makeInMemory(),
        preferences: any PreferencesRepository = InMemoryPreferencesRepository(),
        router: AppRouter = AppRouter(),
        networkMonitor: NetworkMonitor = .shared,
        toasts: ToastCenter = ToastCenter(),
        ratingManager: RatingManager = .shared
    ) {
        self.launchArguments = launchArguments
        self.igdb = igdb
        self.modelContainer = modelContainer
        self.library = SwiftDataLibraryRepository(modelContainer: modelContainer)
        let catalog = GameCatalogRepositoryImpl(service: igdb)
        self.catalog = catalog
        linkResolver = LinkResolverImpl(metadata: linkMetadata, catalog: catalog, cache: linkCache)
        self.preferences = preferences
        self.router = router
        self.networkMonitor = networkMonitor
        self.toasts = toasts
        self.ratingManager = ratingManager
        badges = BadgeCenter(
            library: library,
            preferences: preferences,
            revealsEnabled: !launchArguments.isUITesting || launchArguments.showsBadgeRevealsInUITests
        )
        shareCards = ShareCardRenderer(imagePipeline: launchArguments.usesStubNetwork || launchArguments.simulatesOffline ? .disabled : .default)
        let override = launchArguments.appearance.flatMap { AppearancePreference(rawValue: $0.rawValue) }
        appearance = AppAppearance(preference: preferences.appearance, override: override)
    }

    static func make(launchArguments: LaunchArguments = .current) -> AppDependencies {
        let igdb: any IGDBService
        let linkMetadata: any LinkMetadataService
        if launchArguments.simulatesOffline {
            igdb = OfflineIGDBService()
            linkMetadata = OfflineLinkMetadataService()
            NetworkMonitor.shared.simulateOffline()
        } else if launchArguments.usesStubNetwork {
            igdb = FixtureIGDBService(bundle: .main)
            linkMetadata = FixtureLinkMetadataService(bundle: .main)
        } else {
            igdb = IGDBProxyService(configuration: .current, client: HTTPClient())
            linkMetadata = LiveLinkMetadataService()
        }
        // UI tests and stubbed runs never reuse resolutions from a live run.
        let linkCache: any LinkResolutionCache = launchArguments.usesStubNetwork || launchArguments.simulatesOffline
            ? InMemoryLinkResolutionCache()
            : FileLinkResolutionCache()
        if launchArguments.resetsStore { try? FileManager.default.removeItem(at: FileLinkResolutionCache.defaultURL) }

        let defaults = launchArguments.isUITesting
            ? (UserDefaults(suiteName: uiTestingDefaultsSuite) ?? .standard)
            : .standard
        let preferences = UserDefaultsPreferencesRepository(defaults: defaults)
        if launchArguments.resetsStore { preferences.reset() }
        // Badges describe the library: a fresh or replaced library starts without them (the
        // UI-test preferences suite outlives each run's in-memory store).
        if launchArguments.usesInMemoryStore || launchArguments.seed != nil {
            preferences.badgeUnlocks = [:]
            preferences.shareCount = 0
        }

        let container = ModelContainerFactory.make(
            launchArguments.usesInMemoryStore
                ? .inMemory
                : .onDisk(url: ModelContainerFactory.defaultStoreURL, reset: launchArguments.resetsStore)
        )
        if let seed = launchArguments.seed {
            try? ModelContainerFactory.seed(seed == .demo ? PreviewFixtures.demoBacklog() : [], into: container)
        }

        RatingManager.shared.isEnabled = !launchArguments.isUITesting
        RatingManager.shared.appDidLaunch()

        return AppDependencies(
            launchArguments: launchArguments,
            igdb: igdb,
            linkMetadata: linkMetadata,
            linkCache: linkCache,
            modelContainer: container,
            preferences: preferences
        )
    }

    /// Dependencies for SwiftUI previews: fixtures only, in-memory store, no network.
    static func preview(seed: LaunchArguments.Seed = .demo) -> AppDependencies {
        let container = ModelContainerFactory.makeInMemory()
        try? ModelContainerFactory.seed(seed == .demo ? PreviewFixtures.demoBacklog() : [], into: container)
        return AppDependencies(
            launchArguments: LaunchArguments([]),
            igdb: FixtureIGDBService(bundle: .main),
            modelContainer: container
        )
    }

    /// Whether the onboarding gate should be shown at launch.
    var showsOnboarding: Bool {
        if launchArguments.isUITesting && !launchArguments.showsOnboardingInUITests { return false }
        return !preferences.onboardingStatus.isFinished
    }
}
