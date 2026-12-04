import Foundation
import Testing
import UIKit
@testable import Joylogue

struct AppConfigurationTests {
    @Test func `reads the Info.plist values of the running app`() {
        let configuration = AppConfiguration.current
        #expect(configuration.igdbProxyURL.scheme == "https")
        #expect(configuration.igdbProxyURL.host() == "zbbmxypfrlbgfegekrrp.supabase.co")
        #expect(["/functions/v1/igdb", "/functions/v1/igdb-dev"].contains(configuration.igdbProxyURL.path()))
        #expect(["joylogue-swift", "joylogue-swift-dev"].contains(configuration.urlScheme))
        #expect(!configuration.supabaseAnonKey.isEmpty)
    }

    @Test func `Dev and Prod use matching proxy URL and scheme`() {
        let configuration = AppConfiguration.current
        let isDev = Bundle.main.bundleIdentifier == "com.andyaziri.joylogue.dev"
        #expect(configuration.igdbProxyURL.lastPathComponent == (isDev ? "igdb-dev" : "igdb"))
        #expect(configuration.urlScheme == (isDev ? "joylogue-swift-dev" : "joylogue-swift"))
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
