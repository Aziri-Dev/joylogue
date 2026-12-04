import SwiftUI

/// The games of one genre or platform, most popular first, loaded page by page.
struct BrowseResultsView<ViewModel: BrowseResultsViewModel>: View {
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
            .navigationTitle(Text(viewModel.target.title))
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.load() }
            .accessibilityIdentifier(A11yID.Browse.results)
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
            StateView(title: "No games found", message: "Try another title or check the spelling.", systemImage: "square.stack", iconColor: JLColor.accent) {
                EmptyView()
            }
        case .loaded(let games):
            List {
                ForEach(games) { game in
                    GameListRow(
                        game: game,
                        caption: caption(game),
                        namespace: namespace,
                        identifier: A11yID.Browse.row(game.id),
                        onOpen: { onOpenGame(game) }
                    )
                    .listRowBackground(JLColor.surface)
                    .onAppear {
                        if game.id == games.last?.id { Task { await viewModel.loadNextPage() } }
                    }
                }
                footer
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if viewModel.isLoadingNextPage {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: JLLayout.minTouchTarget)
                .accessibilityLabel(Text("Loading more games"))
                .listRowBackground(Color.clear)
        } else if viewModel.nextPageError != nil {
            Button {
                Task { await viewModel.loadNextPage() }
            } label: {
                Label("Couldn’t load more. Retry", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity, minHeight: JLLayout.minTouchTarget)
            }
            .foregroundStyle(JLColor.accent)
            .listRowBackground(Color.clear)
        }
    }

    private func caption(_ game: Game) -> Text? {
        let year = game.releaseDate?.formatted(Date.FormatStyle(timeZone: .gmt).year())
        let parts = [year, game.genres.first].compactMap(\.self)
        return parts.isEmpty ? nil : Text(verbatim: parts.joined(separator: " · "))
    }
}

#Preview("Filled") {
    NavigationStack {
        BrowseResultsView(viewModel: BrowseResultsViewModelPreview.filled, namespace: nil, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
}

#Preview("Empty, light") {
    NavigationStack {
        BrowseResultsView(viewModel: BrowseResultsViewModelPreview(state: .empty), namespace: nil, onOpenGame: { _ in })
    }
    .preferredColorScheme(.light)
}

#Preview("Error") {
    NavigationStack {
        BrowseResultsView(viewModel: BrowseResultsViewModelPreview(state: .failed(.offline)), namespace: nil, onOpenGame: { _ in })
    }
}

#Preview("AX5") {
    NavigationStack {
        BrowseResultsView(viewModel: BrowseResultsViewModelPreview.filled, namespace: nil, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .dynamicTypeSize(.accessibility5)
}
