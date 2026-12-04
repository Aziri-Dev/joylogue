import Foundation

/// Composition root. Builds every service once and hands it down. Under `-uiTesting` or
/// `-stubNetwork` the IGDB service is replaced with a fixture-backed stub, so UI tests never
/// touch the network.
@MainActor
final class AppDependencies {
    let launchArguments: LaunchArguments
    let igdb: any IGDBService
    let router: AppRouter
    let networkMonitor: NetworkMonitor

    init(
        launchArguments: LaunchArguments,
        igdb: any IGDBService,
        router: AppRouter = AppRouter(),
        networkMonitor: NetworkMonitor = .shared
    ) {
        self.launchArguments = launchArguments
        self.igdb = igdb
        self.router = router
        self.networkMonitor = networkMonitor
    }

    static func make(launchArguments: LaunchArguments = .current) -> AppDependencies {
        let igdb: any IGDBService
        if launchArguments.usesStubNetwork {
            igdb = FixtureIGDBService(bundle: .main)
        } else {
            igdb = IGDBProxyService(configuration: .current, client: HTTPClient())
        }
        return AppDependencies(launchArguments: launchArguments, igdb: igdb)
    }

    /// Dependencies for SwiftUI previews: fixtures only, no network.
    static func preview() -> AppDependencies {
        AppDependencies(
            launchArguments: LaunchArguments([]),
            igdb: FixtureIGDBService(bundle: .main)
        )
    }
}
