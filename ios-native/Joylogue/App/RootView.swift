import StoreKit
import SwiftUI
import TipKit

/// Home · Backlog · Search, with the system (Liquid Glass) tab bar. Each tab owns a zoom
/// namespace shared by its covers (sources) and its pushed detail screens (destinations).
/// Also hosts the app-wide sheets, the onboarding gate, the offline banner and toasts.
struct RootView: View {
    let factory: ScreenFactory
    @Bindable var router: AppRouter
    let toasts: ToastCenter
    let networkMonitor: NetworkMonitor

    @State private var showsOnboarding: Bool
    /// The last badge reveal presented, so closing its sheet never presents it again.
    @State private var presentedReveal: BadgeUnlock?
    /// UI tests keep the tab bar expanded: when it minimizes at the end of a scroll, the content
    /// shifts without its accessibility frames updating, so taps and audits hit stale positions.
    private let tabBarMinimizes: Bool
    @Namespace private var homeZoom
    @Namespace private var backlogZoom
    @Namespace private var searchZoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.requestReview) private var requestReview
    private let ratingManager: RatingManager
    private let badges: BadgeCenter

    init(dependencies: AppDependencies) {
        factory = ScreenFactory(dependencies: dependencies)
        router = dependencies.router
        toasts = dependencies.toasts
        networkMonitor = dependencies.networkMonitor
        showsOnboarding = dependencies.showsOnboarding
        tabBarMinimizes = !dependencies.launchArguments.isUITesting
        ratingManager = dependencies.ratingManager
        badges = dependencies.badges
    }

    var body: some View {
        TabView(selection: $router.selectedTab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                NavigationStack(path: $router.homePath) {
                    factory.home(namespace: homeZoom)
                        .environment(\.showsPopoverTips, isHomeFrontmost)
                        .jlOfflineBanner(isOffline)
                        .navigationDestination(for: AppRoute.self) { destination($0, homeZoom) }
                }
            }
            Tab("Backlog", systemImage: "books.vertical", value: AppTab.backlog) {
                NavigationStack(path: $router.backlogPath) {
                    factory.backlog(namespace: backlogZoom)
                        .jlOfflineBanner(isOffline)
                        .navigationDestination(for: AppRoute.self) { destination($0, backlogZoom) }
                }
            }
            Tab(value: AppTab.search, role: .search) {
                NavigationStack(path: $router.searchPath) {
                    factory.search(query: $router.searchQuery, sourceURL: $router.searchSourceURL, namespace: searchZoom)
                        .jlOfflineBanner(isOffline)
                        .navigationDestination(for: AppRoute.self) { destination($0, searchZoom) }
                }
            }
        }
        .tabBarMinimizeBehavior(tabBarMinimizes ? .onScrollDown : .never)
        .tint(JLColor.accent)
        .overlay(alignment: .top) {
            if let toast = toasts.current {
                ToastBanner(toast: toast) { toasts.dismiss(toast.id) }
                    .padding(.horizontal, JLSpacing.medium)
                    .padding(.top, JLSpacing.xxSmall)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        // With Reduce Motion the toast and the offline banner fade in place instead of sliding.
        .animation(JLMotion.standard(reduceMotion: reduceMotion), value: toasts.current)
        .animation(JLMotion.standard(reduceMotion: reduceMotion), value: networkMonitor.isConnected)
        .sheet(item: $router.sheet) { factory.sheet($0) }
        .fullScreenCover(isPresented: $showsOnboarding) {
            factory.onboarding { showsOnboarding = false }
        }
        .onChange(of: showsOnboarding, initial: true) { _, isShowing in
            ShuffleTip.isOnboardingFinished = !isShowing
        }
        .onChange(of: ratingManager.pendingRequest) { _, request in
            if request != nil { requestReview() }
        }
        .task { await badges.observe() }
        // A reveal waits a moment (the keyboard and the "Added" toast settle; a sheet presented
        // while the search keyboard is dismissing can be dropped) and for any open sheet (the
        // rating that earned it) to close.
        .task(id: badges.reveal) {
            guard badges.reveal != nil else { return }
            try? await Task.sleep(for: .milliseconds(900))
            presentBadgeReveal()
        }
        .onChange(of: router.sheet) { presentBadgeReveal() }
        .environment(\.badgeCenter, badges)
        .onOpenURL { url in
            // Links that don't parse do nothing.
            if let link = DeepLink(url: url) { router.open(link) }
        }
        .accessibilityIdentifier(A11yID.Root.tabView)
    }

    private var isOffline: Bool { !networkMonitor.isConnected }

    /// Home's popover tips show only while nothing covers Home (see `showsPopoverTips`).
    private var isHomeFrontmost: Bool {
        router.selectedTab == .home && router.homePath.isEmpty && router.sheet == nil && !showsOnboarding
    }

    private func presentBadgeReveal() {
        guard router.sheet == nil, !showsOnboarding, let unlock = badges.reveal, unlock != presentedReveal else { return }
        presentedReveal = unlock
        router.present(.badgeReveal(unlock))
    }

    private func destination(_ route: AppRoute, _ namespace: Namespace.ID) -> some View {
        factory.destination(for: route, namespace: namespace)
            .jlOfflineBanner(isOffline)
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
