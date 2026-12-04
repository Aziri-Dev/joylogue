import Foundation
import Testing
@testable import Joylogue

/// Calls the real deployed proxy. Opt-in only:
/// `TEST_RUNNER_RUN_LIVE_TESTS=1 xcodebuild … -scheme "Joylogue Dev" -only-testing:JoylogueTests/LiveIGDBTests test`
/// (xcodebuild forwards `TEST_RUNNER_`-prefixed variables to the test process without the prefix).
@Suite(.enabled(if: ProcessInfo.processInfo.environment["RUN_LIVE_TESTS"] == "1", "Set RUN_LIVE_TESTS=1 to call the live proxy"))
struct LiveIGDBTests {
    @Test func `live search for hades returns games`() async throws {
        let service = IGDBProxyService(configuration: .current, client: HTTPClient())
        let games = try await service.search(query: "hades", limit: 3, offset: 0)
        #expect(!games.isEmpty)
        #expect(games.contains { $0.name.localizedCaseInsensitiveContains("hades") })
    }
}
