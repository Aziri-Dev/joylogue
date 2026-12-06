import SwiftUI
import TipKit

/// Home tab (`app/(tabs)/(home)/index.tsx`): Tonight's Pick, the Getting Started checklist, then
/// Coming Soon, Because you liked, Still on your wishlist and Quick wins. Rails show a skeleton,
/// then content, and disappear when empty; at accessibility sizes they become lists.
struct HomeView<ViewModel: HomeViewModel>: View {
    @State private var viewModel: ViewModel
    let namespace: Namespace.ID?
    let onSearch: () -> Void
    let onOpenGame: (Game) -> Void
    let onOpenCollection: (BacklogStatus) -> Void
    let onOpenFeed: (HomeFeed) -> Void
    let onOpenSettings: () -> Void
    let onAddFromLink: () -> Void
    let onOpenBadges: () -> Void

    /// Popover tips only while Home is the frontmost screen (see `showsPopoverTips`).
    @Environment(\.showsPopoverTips) private var showsPopoverTips

    init(
        viewModel: ViewModel,
        namespace: Namespace.ID?,
        onSearch: @escaping () -> Void,
        onOpenGame: @escaping (Game) -> Void,
        onOpenCollection: @escaping (BacklogStatus) -> Void,
        onOpenFeed: @escaping (HomeFeed) -> Void,
        onOpenSettings: @escaping () -> Void,
        onAddFromLink: @escaping () -> Void = {},
        onOpenBadges: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        self.namespace = namespace
        self.onSearch = onSearch
        self.onOpenGame = onOpenGame
        self.onOpenCollection = onOpenCollection
        self.onOpenFeed = onOpenFeed
        self.onOpenSettings = onOpenSettings
        self.onAddFromLink = onAddFromLink
        self.onOpenBadges = onOpenBadges
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JLColor.background)
            .navigationTitle("Home")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onAddFromLink) {
                        Label("Add from a link", systemImage: "link.badge.plus")
                    }
                    .jlPopoverTip(PasteLinkTip(), isShown: showsPopoverTips)
                    .accessibilityHint(Text("Paste a YouTube, TikTok or store link to find the game"))
                    .accessibilityIdentifier(A11yID.Home.addLinkButton)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenBadges) {
                        Label("Badges", systemImage: "trophy")
                    }
                    .accessibilityIdentifier(A11yID.Home.badgesButton)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenSettings) {
                        Label("Settings", systemImage: "gearshape")
                    }
                    .accessibilityIdentifier(A11yID.Home.settingsButton)
                }
            }
            .task { await viewModel.load() }
            .task { await viewModel.observeLibrary() }
            .hapticFeedback(viewModel.haptic)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.library {
        case .loading:
            ProgressView()
                .accessibilityLabel(Text("Loading"))
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .empty:
            // The library always loads into `.loaded` (an empty library has no pick); kept for
            // exhaustiveness.
            loaded(HomeLibrary(pick: nil, gettingStarted: nil, forgottenSaves: []))
        case .loaded(let library):
            loaded(library)
        }
    }

    private func loaded(_ library: HomeLibrary) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: JLSpacing.xLarge) {
                TonightsPickView(
                    pick: library.pick,
                    isStarting: viewModel.isStarting,
                    namespace: namespace,
                    onOpen: onOpenGame,
                    onStart: { Task { await viewModel.startPlaying() } },
                    onShuffle: { viewModel.shuffle() },
                    onAdd: onSearch
                )
                if let progress = library.gettingStarted {
                    GettingStartedCard(
                        progress: progress,
                        onSaveGame: onSearch,
                        onPickGame: { onOpenCollection(.wantToPlay) },
                        onHide: { viewModel.dismissGettingStarted() }
                    )
                }
                HomeRail(
                    id: HomeFeed.upcoming.rawValue,
                    title: HomeFeed.upcoming.title,
                    subtitle: HomeFeed.upcoming.subtitle,
                    seeAllLabel: HomeFeed.upcoming.seeAllLabel,
                    onSeeAll: { onOpenFeed(.upcoming) },
                    state: viewModel.upcoming.map { $0.map { HomeRailItem(game: $0, caption: HomeCaption.upcoming($0)) } },
                    namespace: namespace,
                    onOpen: onOpenGame
                )
                RecommendationCard(
                    state: viewModel.recommendation,
                    isAdding: viewModel.isAddingRecommendation,
                    namespace: namespace,
                    onOpen: onOpenGame,
                    onAdd: { Task { await viewModel.addRecommendation() } }
                )
                HomeRail(
                    id: "wishlist",
                    title: "Still on your wishlist",
                    seeAllLabel: "See all \(String(localized: "Still on your wishlist"))",
                    onSeeAll: { onOpenCollection(.wantToPlay) },
                    state: library.forgottenSaves.isEmpty
                        ? .empty
                        : .loaded(library.forgottenSaves.map { HomeRailItem(game: $0.entry.game, caption: HomeCaption.forgotten($0)) }),
                    namespace: namespace,
                    onOpen: onOpenGame
                )
                HomeRail(
                    id: HomeFeed.quickWins.rawValue,
                    title: HomeFeed.quickWins.title,
                    subtitle: HomeFeed.quickWins.subtitle,
                    seeAllLabel: HomeFeed.quickWins.seeAllLabel,
                    onSeeAll: { onOpenFeed(.quickWins) },
                    state: viewModel.quickWins.map { $0.map { HomeRailItem(game: $0.game, caption: HomeCaption.quickWin($0)) } },
                    namespace: namespace,
                    onOpen: onOpenGame
                )
            }
            .padding(.bottom, JLSpacing.xLarge)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .jlHeroScrollEdge()
        .accessibilityIdentifier(A11yID.Home.screen)
    }
}

#Preview("Filled") {
    NavigationStack {
        HomeView(viewModel: HomeViewModelPreview.demo, namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenCollection: { _ in }, onOpenFeed: { _ in }, onOpenSettings: {})
    }
    .environment(\.imagePipeline, .disabled)
}

#Preview("Filled, light") {
    NavigationStack {
        HomeView(viewModel: HomeViewModelPreview.demo, namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenCollection: { _ in }, onOpenFeed: { _ in }, onOpenSettings: {})
    }
    .environment(\.imagePipeline, .disabled)
    .preferredColorScheme(.light)
}

#Preview("Empty") {
    NavigationStack {
        HomeView(viewModel: HomeViewModelPreview.empty, namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenCollection: { _ in }, onOpenFeed: { _ in }, onOpenSettings: {})
    }
}

#Preview("Error") {
    NavigationStack {
        HomeView(viewModel: HomeViewModelPreview(library: .failed(.server)), namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenCollection: { _ in }, onOpenFeed: { _ in }, onOpenSettings: {})
    }
}

#Preview("AX5") {
    NavigationStack {
        HomeView(viewModel: HomeViewModelPreview.demo, namespace: nil, onSearch: {}, onOpenGame: { _ in }, onOpenCollection: { _ in }, onOpenFeed: { _ in }, onOpenSettings: {})
    }
    .environment(\.imagePipeline, .disabled)
    .dynamicTypeSize(.accessibility5)
}
