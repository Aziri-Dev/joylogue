import SwiftUI
import UIKit

@main
struct JoylogueApp: App {
    @State private var dependencies: AppDependencies

    init() {
        let dependencies = AppDependencies.make()
        JoylogueTips.configure(isUITesting: dependencies.launchArguments.isUITesting, preferences: dependencies.preferences)
        if dependencies.launchArguments.disablesAnimations {
            UIView.setAnimationsEnabled(false)
        }
        self.dependencies = dependencies
    }

    var body: some Scene {
        WindowGroup {
            content
                .preferredColorScheme(colorScheme)
                .environment(\.imagePipeline, dependencies.launchArguments.usesStubNetwork ? .disabled : .default)
                .transaction { transaction in
                    if dependencies.launchArguments.disablesAnimations { transaction.disablesAnimations = true }
                }
                .task { dependencies.networkMonitor.start() }
        }
    }

    @ViewBuilder
    private var content: some View {
        #if DEBUG
        if dependencies.launchArguments.showsDesignTokens {
            NavigationStack { DesignTokensView() }
        } else {
            RootView(dependencies: dependencies)
        }
        #else
        RootView(dependencies: dependencies)
        #endif
    }

    /// Dark is the default appearance (plan §3.1). Settings → Appearance arrives in M2.
    private var colorScheme: ColorScheme? {
        switch dependencies.launchArguments.appearance {
        case .light: .light
        case .system: nil
        case .dark, nil: .dark
        }
    }
}
