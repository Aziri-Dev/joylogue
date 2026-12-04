import Foundation
import Testing
import UIKit
@testable import Joylogue

struct AppConfigurationTests {
    @Test func `reads the Info.plist values of the running app`() {
        let configuration = AppConfiguration.current
        #expect(configuration.igdbProxyURL.scheme == "https")
        #expect(configuration.igdbProxyURL.host() == "zbbmxypfrlbgfegekrrp.supabase.co")
        #expect(configuration.igdbProxyURL.path() == "/functions/v1/igdb")
        #expect(configuration.urlScheme == "joylogue-swift")
        #expect(Bundle.main.bundleIdentifier == "com.andyaziri.joylogue")
        #expect(!configuration.supabaseAnonKey.isEmpty)
    }

    @Test func `rejects missing or unexpanded values`() {
        #expect(throws: AppConfiguration.ConfigurationError.missing("JLIGDBProxyURL")) {
            try AppConfiguration(infoDictionary: [:])
        }
        #expect(throws: AppConfiguration.ConfigurationError.missing("JLSupabaseAnonKey")) {
            try AppConfiguration(infoDictionary: [
                "JLIGDBProxyURL": "https://x.supabase.co/functions/v1/igdb",
                "JLSupabaseAnonKey": "$(SUPABASE_ANON_KEY)",
                "JLURLScheme": "joylogue-swift",
            ])
        }
        #expect(throws: AppConfiguration.ConfigurationError.invalid("JLIGDBProxyURL")) {
            try AppConfiguration(infoDictionary: [
                "JLIGDBProxyURL": "http://insecure.example",
                "JLSupabaseAnonKey": "k",
                "JLURLScheme": "s",
            ])
        }
    }

    @Test func `detects legacy JWT keys`() throws {
        let jwt = AppConfiguration(igdbProxyURL: URL(string: "https://x")!, supabaseAnonKey: "eyJhbGciOi", urlScheme: "s")
        let publishable = AppConfiguration(igdbProxyURL: URL(string: "https://x")!, supabaseAnonKey: "sb_publishable_x", urlScheme: "s")
        #expect(jwt.anonKeyIsLegacyJWT)
        #expect(!publishable.anonKeyIsLegacyJWT)
    }
}

struct LaunchArgumentsTests {
    @Test func `parses the M0 launch arguments`() {
        let arguments = LaunchArguments(["app", "-uiTesting", "-appearance", "light"])
        #expect(arguments.isUITesting)
        #expect(arguments.usesStubNetwork)
        #expect(arguments.appearance == .light)
        #expect(!LaunchArguments(["app"]).usesStubNetwork)
        #expect(LaunchArguments(["app", "-stubNetwork"]).usesStubNetwork)
        #expect(LaunchArguments(["app", "-appearance"]).appearance == nil)
    }

    @Test func `parses the M1 launch arguments`() {
        let arguments = LaunchArguments(["app", "-uiTesting", "-seed", "demo", "-resetStore", "-disableAnimations", "-onboarding"])
        #expect(arguments.seed == .demo)
        #expect(arguments.resetsStore)
        #expect(arguments.disablesAnimations)
        #expect(arguments.usesInMemoryStore)
        #expect(arguments.showsOnboardingInUITests)
        #expect(LaunchArguments(["app", "-seed", "empty"]).seed == .empty)
        #expect(LaunchArguments(["app", "-seed", "lots"]).seed == nil)
        #expect(!LaunchArguments(["app"]).usesInMemoryStore)
        #expect(LaunchArguments(["app", "-simulateOffline"]).simulatesOffline)
    }

    @Test func `-uiTesting with -seed demo starts with the demo backlog in memory`() async throws {
        let dependencies = AppDependencies.make(launchArguments: LaunchArguments(["app", "-uiTesting", "-seed", "demo"]))
        #expect(try await dependencies.library.entries().count == 12)
        #expect(!dependencies.showsOnboarding)
        let empty = AppDependencies.make(launchArguments: LaunchArguments(["app", "-uiTesting", "-seed", "empty"]))
        #expect(try await empty.library.entries().isEmpty)
    }

    @Test func `-stubNetwork swaps in the fixture service`() async throws {
        let dependencies = AppDependencies.make(launchArguments: LaunchArguments(["app", "-stubNetwork"]))
        #expect(dependencies.igdb is FixtureIGDBService)
        #expect(try await dependencies.igdb.search(query: "hades", limit: 3, offset: 0).count == 3)
        #expect(AppDependencies.make(launchArguments: LaunchArguments(["app"])).igdb is IGDBProxyService)
    }
}

struct UserFacingErrorTests {
    @Test(arguments: [
        (HTTPClientError.offline as any Error, UserFacingError.offline),
        (HTTPClientError.timeout, .timeout),
        (HTTPClientError.status(429), .rateLimited),
        (HTTPClientError.status(500), .server),
        (IGDBServiceError.notFound, .notFound),
        (IGDBServiceError.proxy(status: 429, code: nil), .rateLimited),
        (IGDBServiceError.proxy(status: 504, code: nil), .timeout),
        (IGDBServiceError.http(.offline), .offline),
        (IGDBServiceError.decoding, .server),
        (URLError(.notConnectedToInternet), .offline),
        (CocoaError(.fileNoSuchFile), .server),
    ])
    func `maps lower-level errors`(error: any Error, expected: UserFacingError) {
        #expect(UserFacingError(error) == expected)
    }

    @Test func `only notFound hides Retry`() {
        #expect(UserFacingError.allCases.filter { !$0.isRetryable } == [.notFound])
    }
}

struct LoadStateTests {
    @Test func `exposes value, loading and error`() {
        #expect(LoadState<Int>.loaded(3).value == 3)
        #expect(LoadState<Int>.loading.isLoading)
        #expect(LoadState<Int>.failed(.offline).error == .offline)
        #expect(LoadState<Int>.empty.value == nil)
    }
}

struct DesignTokenTests {
    @Test(arguments: JLColor.assetNames)
    func `color token exists with light and dark variants`(name: String) throws {
        let color = try #require(UIColor(named: name))
        let light = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        let dark = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        if name != "JLCoverScrim" { #expect(light != dark) }
    }
}
