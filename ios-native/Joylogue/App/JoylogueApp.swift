import SwiftUI

@main
struct JoylogueApp: App {
    @State private var dependencies = AppDependencies.make()

    var body: some Scene {
        WindowGroup {
            content
                .preferredColorScheme(colorScheme)
                .task { dependencies.networkMonitor.start() }
        }
    }

    @ViewBuilder
    private var content: some View {
        #if DEBUG
        if dependencies.launchArguments.showsDesignTokens {
            NavigationStack { DesignTokensView() }
        } else {
            RootView(router: dependencies.router)
        }
        #else
        RootView(router: dependencies.router)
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
