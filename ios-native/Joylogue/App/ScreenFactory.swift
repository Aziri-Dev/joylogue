import SwiftUI

/// Builds every screen with its real view model. The only place (besides `AppDependencies`)
/// that knows the concrete `…ViewModelImpl` types; features stay generic over their protocols.
@MainActor
struct ScreenFactory {
    let dependencies: AppDependencies

    private var router: AppRouter { dependencies.router }

    func search(query: Binding<String>, namespace: Namespace.ID) -> some View {
        SearchView(
            viewModel: SearchViewModelImpl(
                catalog: dependencies.catalog,
                library: dependencies.library,
                preferences: dependencies.preferences,
                toasts: dependencies.toasts
            ),
            query: query,
            namespace: namespace,
            onOpenGame: { game in router.push(.game(id: game.id, preview: game)) }
        )
    }

    @ViewBuilder
    func destination(for route: AppRoute, namespace: Namespace.ID) -> some View {
        switch route {
        case .game(let id, let preview):
            GameDetailView(
                viewModel: GameDetailViewModelImpl(
                    gameID: id,
                    preview: preview,
                    catalog: dependencies.catalog,
                    library: dependencies.library,
                    toasts: dependencies.toasts
                ),
                namespace: namespace,
                onOpenProgress: { router.present(.progress(gameID: $0)) },
                onOpenRating: { router.present(.rating(gameID: $0)) },
                onRemoved: { router.pop() }
            )
        case .collection:
            EmptyView()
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
        }
    }
}
