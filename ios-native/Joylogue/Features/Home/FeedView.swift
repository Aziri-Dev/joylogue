import SwiftUI

/// The full list behind a Home rail's "See all", with an in-screen search.
struct FeedView<ViewModel: FeedViewModel>: View {
    @State private var viewModel: ViewModel
    let namespace: Namespace.ID?
    let onOpenGame: (Game) -> Void

    init(viewModel: ViewModel, namespace: Namespace.ID?, onOpenGame: @escaping (Game) -> Void) {
        self.viewModel = viewModel
        self.namespace = namespace
        self.onOpenGame = onOpenGame
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JLColor.background)
            .navigationTitle(Text(viewModel.feed.title))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $viewModel.query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(viewModel.feed.searchPrompt))
            .task { await viewModel.load() }
            .accessibilityIdentifier(A11yID.Feed.screen)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            GameListSkeleton()
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .empty:
            StateView(title: "Nothing here yet", message: emptyMessage, systemImage: "sparkles", iconColor: JLColor.accent) { EmptyView() }
        case .loaded:
            let visible = viewModel.visible
            if visible.isEmpty {
                StateView(
                    title: "No matching games",
                    message: "Try searching with a different title.",
                    systemImage: "magnifyingglass",
                    iconColor: JLColor.accent
                ) { EmptyView() }
            } else {
                list(visible)
            }
        }
    }

    private var emptyMessage: LocalizedStringResource {
        switch viewModel.feed {
        case .upcoming: "Check back when more games are available."
        case .quickWins: "Add shorter games to Want to Play and they will appear here when playtime data is available."
        }
    }

    private func list(_ entries: [FeedEntry]) -> some View {
        List(entries) { entry in
            GameListRow(
                game: entry.game,
                caption: caption(entry),
                namespace: namespace,
                identifier: A11yID.Feed.row(entry.game.id),
                onOpen: { onOpenGame(entry.game) }
            )
            .listRowBackground(JLColor.surface)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .accessibilityIdentifier(A11yID.Feed.list)
    }

    private func caption(_ entry: FeedEntry) -> Text {
        if let win = entry.quickWin { return HomeCaption.quickWin(win) }
        return HomeCaption.upcoming(entry.game)
    }
}

#Preview("Upcoming") {
    NavigationStack {
        FeedView(viewModel: FeedViewModelPreview.upcoming, namespace: nil, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
}

#Preview("Quick wins, light") {
    NavigationStack {
        FeedView(viewModel: FeedViewModelPreview.quickWins, namespace: nil, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .preferredColorScheme(.light)
}

#Preview("Empty") {
    NavigationStack {
        FeedView(viewModel: FeedViewModelPreview(feed: .quickWins, state: .empty), namespace: nil, onOpenGame: { _ in })
    }
}

#Preview("Error") {
    NavigationStack {
        FeedView(viewModel: FeedViewModelPreview(state: .failed(.offline)), namespace: nil, onOpenGame: { _ in })
    }
}

#Preview("AX5") {
    NavigationStack {
        FeedView(viewModel: FeedViewModelPreview.quickWins, namespace: nil, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .dynamicTypeSize(.accessibility5)
}
