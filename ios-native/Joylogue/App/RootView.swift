import SwiftUI

/// Home · Backlog · Search, with the system (Liquid Glass) tab bar.
struct RootView: View {
    @Bindable var router: AppRouter

    var body: some View {
        TabView(selection: $router.selectedTab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                NavigationStack(path: $router.homePath) {
                    HomeView(onSearch: { router.show(.search) })
                }
            }
            Tab("Backlog", systemImage: "books.vertical", value: AppTab.backlog) {
                NavigationStack(path: $router.backlogPath) {
                    BacklogView(onSearch: { router.show(.search) })
                }
            }
            Tab(value: AppTab.search, role: .search) {
                NavigationStack(path: $router.searchPath) {
                    SearchView(query: $router.searchQuery)
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(JLColor.accent)
        .accessibilityIdentifier(A11yID.Root.tabView)
    }
}

#Preview("Dark") {
    RootView(router: AppRouter())
        .preferredColorScheme(.dark)
}

#Preview("Light") {
    RootView(router: AppRouter())
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    RootView(router: AppRouter())
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
