import SwiftUI

/// Builds every screen with its real view model. The only place (besides `AppDependencies`)
/// that knows the concrete `…ViewModelImpl` types; features stay generic over their protocols.
@MainActor
struct ScreenFactory {
    let dependencies: AppDependencies

    private var router: AppRouter { dependencies.router }

    func search(query: Binding<String>, sourceURL: Binding<URL?>, namespace: Namespace.ID) -> some View {
        SearchView(
            viewModel: SearchViewModelImpl(
                catalog: dependencies.catalog,
                library: dependencies.library,
                preferences: dependencies.preferences,
                toasts: dependencies.toasts
            ),
            query: query,
            sourceURL: sourceURL,
            namespace: namespace,
            onOpenGame: { game in router.push(.game(id: game.id, preview: game, sourceURL: router.searchSourceURL)) },
            onBrowse: { router.push(.browse($0)) },
            onOpenPlatformList: { router.push(.platformList) }
        )
    }

    func home(namespace: Namespace.ID) -> some View {
        HomeView(
            viewModel: HomeViewModelImpl(
                library: dependencies.library,
                catalog: dependencies.catalog,
                preferences: dependencies.preferences,
                toasts: dependencies.toasts
            ),
            namespace: namespace,
            onSearch: { router.show(.search) },
            onOpenGame: { game in router.push(.game(id: game.id, preview: game)) },
            onOpenCollection: { router.push(.collection(status: $0)) },
            onOpenFeed: { router.push(.feed($0)) },
            onOpenSettings: { router.push(.settings) },
            onAddFromLink: { router.push(.addFromLink(url: nil)) },
            onOpenBadges: { router.push(.badges) }
        )
    }

    func backlog(namespace: Namespace.ID) -> some View {
        BacklogView(
            viewModel: BacklogViewModelImpl(library: dependencies.library),
            namespace: namespace,
            onSearch: { router.show(.search) },
            onOpenGame: { game in router.push(.game(id: game.id, preview: game)) },
            onOpenProgress: { router.present(.progress(gameID: $0)) },
            onOpenCollection: { router.push(.collection(status: $0)) }
        )
    }

    func onboarding(onFinished: @escaping () -> Void) -> some View {
        OnboardingView(
            viewModel: OnboardingViewModelImpl(
                preferences: dependencies.preferences,
                catalog: dependencies.catalog,
                library: dependencies.library,
                toasts: dependencies.toasts
            ),
            onFinished: onFinished
        )
    }

    @ViewBuilder
    func destination(for route: AppRoute, namespace: Namespace.ID) -> some View {
        switch route {
        case .game(let id, let preview, let sourceURL):
            GameDetailView(
                viewModel: GameDetailViewModelImpl(
                    gameID: id,
                    preview: preview,
                    sourceURL: sourceURL,
                    catalog: dependencies.catalog,
                    library: dependencies.library,
                    toasts: dependencies.toasts,
                    shareCards: dependencies.shareCards
                ),
                namespace: namespace,
                onOpenProgress: { router.present(.progress(gameID: $0)) },
                onOpenRating: { router.present(.rating(gameID: $0)) },
                onRemoved: { router.pop() }
            )
        case .collection(let status):
            StatusCollectionView(
                viewModel: StatusCollectionViewModelImpl(status: status, library: dependencies.library, toasts: dependencies.toasts, shareCards: dependencies.shareCards),
                namespace: namespace,
                onOpenGame: { game in router.push(.game(id: game.id, preview: game)) }
            )
        case .feed(let feed):
            FeedView(
                viewModel: FeedViewModelImpl(
                    feed: feed,
                    catalog: dependencies.catalog,
                    library: dependencies.library,
                    preferences: dependencies.preferences
                ),
                namespace: namespace,
                onOpenGame: { game in router.push(.game(id: game.id, preview: game)) }
            )
        case .browse(let target):
            BrowseResultsView(
                viewModel: BrowseResultsViewModelImpl(target: target, catalog: dependencies.catalog),
                namespace: namespace,
                onOpenGame: { game in router.push(.game(id: game.id, preview: game)) }
            )
        case .addFromLink(let url):
            AddGameView(
                viewModel: AddGameViewModelImpl(
                    initialURL: url,
                    resolver: dependencies.linkResolver,
                    library: dependencies.library,
                    toasts: dependencies.toasts
                ),
                onOpenGame: { game, sourceURL in router.push(.game(id: game.id, preview: game, sourceURL: sourceURL)) },
                onSearchFallback: { router.searchFallback(query: $0.query, sourceURL: $0.sourceURL) }
            )
        case .badges:
            BadgesView(
                viewModel: BadgesViewModelImpl(center: dependencies.badges, library: dependencies.library),
                onOpen: { router.push(.badge($0)) }
            )
        case .badge(let badge):
            BadgeDetailView(viewModel: BadgeDetailViewModelImpl(badge: badge, center: dependencies.badges))
        case .platformList:
            PlatformListView(onOpen: { router.push(.browse($0)) })
        case .settings:
            SettingsView(
                viewModel: SettingsViewModelImpl(
                    preferences: dependencies.preferences,
                    library: dependencies.library,
                    appearance: dependencies.appearance,
                    toasts: dependencies.toasts,
                    shareCards: dependencies.shareCards
                )
            )
        }
    }

    @ViewBuilder
    func sheet(_ sheet: AppSheet) -> some View {
        switch sheet {
        case .progress(let gameID):
            ProgressSheet(
                viewModel: ProgressViewModelImpl(library: dependencies.library, toasts: dependencies.toasts, gameID: gameID),
                onRate: { router.present(.rating(gameID: gameID)) }
            )
        case .rating(let gameID):
            RatingSheet(viewModel: RatingViewModelImpl(library: dependencies.library, toasts: dependencies.toasts, gameID: gameID))
        case .badgeReveal(let unlock):
            BadgeRevealView(unlock: unlock) {
                dependencies.badges.dismissReveal(unlock)
                router.sheet = nil
                router.push(.badges)
            }
            .onDisappear { dependencies.badges.dismissReveal(unlock) }
        }
    }
}
