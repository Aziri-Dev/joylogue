import SwiftUI

/// Backlog tab (`app/(tabs)/(backlog)/index.tsx`): the Playing Now carousel, the whole library
/// as a shelf and 2×2 status cards with counts. An empty library shows a real empty state.
/// At accessibility sizes the carousel and shelf become vertical lists and the cards one column.
struct BacklogView<ViewModel: BacklogViewModel>: View {
    @State private var viewModel: ViewModel
    let namespace: Namespace.ID?
    let onSearch: () -> Void
    let onOpenGame: (Game) -> Void
    let onOpenProgress: (Int) -> Void
    let onOpenCollection: (BacklogStatus?) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(
        viewModel: ViewModel,
        namespace: Namespace.ID?,
        onSearch: @escaping () -> Void,
        onOpenGame: @escaping (Game) -> Void,
        onOpenProgress: @escaping (Int) -> Void,
        onOpenCollection: @escaping (BacklogStatus?) -> Void
    ) {
        self.viewModel = viewModel
        self.namespace = namespace
        self.onSearch = onSearch
        self.onOpenGame = onOpenGame
        self.onOpenProgress = onOpenProgress
        self.onOpenCollection = onOpenCollection
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JLColor.background)
            .navigationTitle("Backlog")
            .task { await viewModel.load() }
            .task { await viewModel.observeLibrary() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .accessibilityLabel(Text("Loading"))
        case .empty:
            EmptyStateView(
                title: "Your backlog is empty",
                message: "Search by title, then add it directly to your backlog.",
                systemImage: "books.vertical",
                action: .init(title: "Search games", identifier: A11yID.Backlog.searchButton, perform: onSearch)
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11yID.Backlog.emptyState)
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .loaded(let screen):
            loaded(screen)
        }
    }

    private func loaded(_ screen: BacklogScreen) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: JLSpacing.large) {
                SectionHeader(title: "Playing Now", seeAllLabel: "View all games currently playing", identifier: A11yID.Backlog.playingNowSeeAll) {
                    onOpenCollection(.playing)
                }
                PlayingNowCarousel(entries: screen.playing, namespace: namespace, onOpen: onOpenGame, onUpdateProgress: onOpenProgress)

                Text("Library")
                    .jlRailHeading()
                    .foregroundStyle(JLColor.textPrimary)
                    .padding(.horizontal, JLSpacing.medium)
                AllGamesCard(entries: screen.all, namespace: namespace, onOpenGame: onOpenGame) {
                    onOpenCollection(nil)
                }
                StatusCardGrid(summaries: screen.statuses, onOpen: onOpenCollection)
            }
            .padding(.vertical, JLSpacing.medium)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier(A11yID.Backlog.screen)
    }
}

/// A section heading with a "see all" chevron; reads "{title}, see all" as one control.
struct SectionHeader: View {
    let title: LocalizedStringResource
    let seeAllLabel: LocalizedStringResource
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: JLSpacing.xSmall) {
                Text(title)
                    .font(JLFont.railHeading)
                    .foregroundStyle(JLColor.textPrimary)
                Image(systemName: "chevron.right")
                    .font(JLFont.callout.weight(.semibold))
                    .foregroundStyle(JLColor.textSecondary)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
            }
            .frame(minHeight: JLLayout.minTouchTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, JLSpacing.medium)
        .accessibilityLabel(Text(seeAllLabel))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(identifier)
    }
}

#Preview("Filled") {
    NavigationStack {
        BacklogView(viewModel: BacklogViewModelPreview.demo, namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenProgress: { _ in }, onOpenCollection: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
}

#Preview("Filled, light") {
    NavigationStack {
        BacklogView(viewModel: BacklogViewModelPreview.demo, namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenProgress: { _ in }, onOpenCollection: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .preferredColorScheme(.light)
}

#Preview("Empty") {
    NavigationStack {
        BacklogView(viewModel: BacklogViewModelPreview(state: .empty), namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenProgress: { _ in }, onOpenCollection: { _ in })
    }
}

#Preview("Error") {
    NavigationStack {
        BacklogView(viewModel: BacklogViewModelPreview(state: .failed(.server)), namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenProgress: { _ in }, onOpenCollection: { _ in })
    }
}

#Preview("AX5") {
    NavigationStack {
        BacklogView(viewModel: BacklogViewModelPreview.demo, namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenProgress: { _ in }, onOpenCollection: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .dynamicTypeSize(.accessibility5)
}
