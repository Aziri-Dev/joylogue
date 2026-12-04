import SwiftUI

/// Home · Backlog · Search, with the system (Liquid Glass) tab bar. Each tab owns a zoom
/// namespace shared by its covers (sources) and its pushed detail screens (destinations).
/// Also hosts the app-wide sheets, the onboarding gate, the offline banner and toasts.
struct RootView: View {
    let factory: ScreenFactory
    @Bindable var router: AppRouter
    let toasts: ToastCenter
    let networkMonitor: NetworkMonitor

    @State private var showsOnboarding: Bool
    @Namespace private var homeZoom
    @Namespace private var backlogZoom
    @Namespace private var searchZoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(dependencies: AppDependencies) {
        factory = ScreenFactory(dependencies: dependencies)
        router = dependencies.router
        toasts = dependencies.toasts
        networkMonitor = dependencies.networkMonitor
        showsOnboarding = dependencies.showsOnboarding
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
                    factory.backlog(namespace: backlogZoom)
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
        .safeAreaInset(edge: .top, spacing: 0) {
            if !networkMonitor.isConnected {
                OfflineBanner()
                    .padding(.bottom, JLSpacing.xxSmall)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            if let toast = toasts.current {
                ToastBanner(toast: toast) { toasts.dismiss(toast.id) }
                    .padding(.horizontal, JLSpacing.medium)
                    .padding(.top, JLSpacing.xxSmall)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: toasts.current)
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: networkMonitor.isConnected)
        .sheet(item: $router.sheet) { factory.sheet($0) }
        .fullScreenCover(isPresented: $showsOnboarding) {
            factory.onboarding { showsOnboarding = false }
        }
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

#Preview("Empty, AX5") {
    RootView(dependencies: .preview(seed: .empty))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
