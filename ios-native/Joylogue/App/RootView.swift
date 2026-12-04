import SwiftUI

/// Home · Backlog · Search, with the system (Liquid Glass) tab bar. Each tab owns a zoom
/// namespace shared by its covers (sources) and its pushed detail screens (destinations).
struct RootView: View {
    let factory: ScreenFactory
    @Bindable var router: AppRouter

    @Namespace private var homeZoom
    @Namespace private var backlogZoom
    @Namespace private var searchZoom

    init(dependencies: AppDependencies) {
        factory = ScreenFactory(dependencies: dependencies)
        router = dependencies.router
    }

    var body: some View {
        TabView(selection: $router.selectedTab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                NavigationStack(path: $router.homePath) {
                    HomeView(onSearch: { router.show(.search) })
                        .navigationDestination(for: AppRoute.self) { factory.destination(for: $0, namespace: homeZoom) }
                }
            }
            Tab("Backlog", systemImage: "books.vertical", value: AppTab.backlog) {
                NavigationStack(path: $router.backlogPath) {
                    BacklogView(onSearch: { router.show(.search) })
                        .navigationDestination(for: AppRoute.self) { factory.destination(for: $0, namespace: backlogZoom) }
                }
            }
            Tab(value: AppTab.search, role: .search) {
                NavigationStack(path: $router.searchPath) {
                    factory.search(query: $router.searchQuery, namespace: searchZoom)
                        .navigationDestination(for: AppRoute.self) { factory.destination(for: $0, namespace: searchZoom) }
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(JLColor.accent)
        .sheet(item: $router.sheet) { factory.sheet($0) }
        .accessibilityIdentifier(A11yID.Root.tabView)
    }
}

#Preview("Dark") {
    RootView(dependencies: .preview())
        .environment(\.imagePipeline, .disabled)
        .preferredColorScheme(.dark)
}

#Preview("Light") {
    RootView(dependencies: .preview())
        .environment(\.imagePipeline, .disabled)
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    RootView(dependencies: .preview(seed: .empty))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
