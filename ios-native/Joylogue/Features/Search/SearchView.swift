import SwiftUI

/// Search tab (`Tab(role: .search)`): minimum 2 characters, 300 ms debounce through
/// `.task(id:)`, 12 results per page with infinite scrolling, filters in a toolbar menu, quick add.
/// Under two characters it shows Browse (platforms and genres).
/// The query lives in `AppRouter` so link import can prefill it; when it falls back here, a banner
/// shows the kept link and the next game added is saved with it.
struct SearchView<ViewModel: SearchViewModel>: View {
    @State private var viewModel: ViewModel
    @Binding var query: String
    @Binding var sourceURL: URL?
    let namespace: Namespace.ID
    let onOpenGame: (Game) -> Void
    var onBrowse: (BrowseTarget) -> Void = { _ in }
    var onOpenPlatformList: () -> Void = {}

    init(
        viewModel: ViewModel,
        query: Binding<String>,
        sourceURL: Binding<URL?> = .constant(nil),
        namespace: Namespace.ID,
        onOpenGame: @escaping (Game) -> Void,
        onBrowse: @escaping (BrowseTarget) -> Void = { _ in },
        onOpenPlatformList: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        _query = query
        _sourceURL = sourceURL
        self.namespace = namespace
        self.onOpenGame = onOpenGame
        self.onBrowse = onBrowse
        self.onOpenPlatformList = onOpenPlatformList
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JLColor.background)
            .navigationTitle("Search")
            // `.always`: the default drawer collapses on non-scrolling content and clips the prompt.
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search games"))
            .toolbar {
                if viewModel.phase != .idle {
                    ToolbarItem(placement: .topBarTrailing) {
                        SearchFilterMenu(filters: $viewModel.filters)
                    }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if let source = SourceClassifier.source(for: sourceURL) {
                    LinkSourceBanner(source: source) { sourceURL = nil }
                        .padding(.horizontal, JLSpacing.medium)
                        .padding(.vertical, JLSpacing.xxSmall)
                }
            }
            .task(id: query) { await viewModel.queryChanged(query) }
            .task { await viewModel.observeLibrary() }
            .sensoryFeedback(.success, trigger: viewModel.addedCount)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle:
            // Fewer than two characters: browse by platform and genre.
            BrowseView(onOpen: onBrowse, onOpenPlatformList: onOpenPlatformList)
        case .results(.loading):
            SearchSkeletonList()
        case .results(.failed(let error)):
            ErrorStateView(error: error) {
                Task { await viewModel.retry() }
            }
        case .results(.empty):
            StateView(
                title: "No games found",
                message: "Try another title or check the spelling.",
                systemImage: "magnifyingglass",
                iconColor: JLColor.accent
            ) { EmptyView() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11yID.Search.emptyState)
        case .results(.loaded(let results)) where results.games.isEmpty:
            StateView(
                title: "No games match these filters",
                message: "Try another release or backlog filter.",
                systemImage: "line.3.horizontal.decrease.circle",
                iconColor: JLColor.accent
            ) {
                Button("Reset filters") { viewModel.filters = SearchFilters() }
                    .buttonStyle(.jlPrimary)
            }
        case .results(.loaded(let results)):
            resultsList(results.games)
        }
    }

    private func resultsList(_ games: [Game]) -> some View {
        List {
            ForEach(games) { game in
                SearchResultRow(
                    game: game,
                    status: viewModel.status(for: game.id),
                    isAdding: viewModel.isAdding(game.id),
                    namespace: namespace,
                    onOpen: { onOpenGame(game) },
                    onAdd: {
                        Task {
                            // One link, one game: the source is used once.
                            if await viewModel.quickAdd(game, sourceURL: sourceURL) { sourceURL = nil }
                        }
                    }
                )
                .listRowBackground(JLColor.surface)
                .onAppear {
                    if game.id == games.last?.id {
                        Task { await viewModel.loadNextPage() }
                    }
                }
            }
            footer
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .accessibilityIdentifier(A11yID.Search.results)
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
                Label("Load more", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity, minHeight: JLLayout.minTouchTarget)
            }
            .foregroundStyle(JLColor.accent)
            .accessibilityIdentifier(A11yID.Search.loadMore)
            .listRowBackground(Color.clear)
        }
    }
}

/// The filter `Menu` with three inline pickers. The icon fills while a filter is active, and the
/// accessibility value says so (never color or shape alone).
private struct SearchFilterMenu: View {
    @Binding var filters: SearchFilters

    var body: some View {
        Menu {
            Picker(selection: $filters.backlog) {
                ForEach(SearchFilters.Backlog.allCases) { Text($0.label).tag($0) }
            } label: {
                Text("Backlog")
            }
            .pickerStyle(.menu)
            Picker(selection: $filters.release) {
                ForEach(SearchFilters.Release.allCases) { Text($0.label).tag($0) }
            } label: {
                Text("Release")
            }
            .pickerStyle(.menu)
            Picker(selection: $filters.sort) {
                ForEach(SearchFilters.Sort.allCases) { Text($0.label).tag($0) }
            } label: {
                Text("Sort by")
            }
            .pickerStyle(.menu)
        } label: {
            Label("Search filters", systemImage: filters.isActive
                ? "line.3.horizontal.decrease.circle.fill"
                : "line.3.horizontal.decrease.circle")
        }
        .accessibilityValue(filters.isActive ? Text("Filters active") : Text("No filters"))
        .accessibilityIdentifier(A11yID.Search.filterMenu)
    }
}

/// Placeholder rows while the first page loads.
private struct SearchSkeletonList: View {
    var body: some View {
        List {
            ForEach(0..<6, id: \.self) { index in
                SearchResultRow(
                    game: Game(id: -index - 1, name: "Loading game title", platforms: ["Platform", "Platform"]),
                    status: nil,
                    isAdding: false,
                    namespace: nil,
                    onOpen: {},
                    onAdd: {}
                )
                .listRowBackground(JLColor.surface)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .redacted(reason: .placeholder)
        .disabled(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}

#Preview("Filled") {
    @Previewable @Namespace var namespace
    NavigationStack {
        SearchView(viewModel: SearchViewModelPreview.filled, query: .constant("hades"), namespace: namespace, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
}

#Preview("Empty") {
    @Previewable @Namespace var namespace
    NavigationStack {
        SearchView(viewModel: SearchViewModelPreview(phase: .results(.empty)), query: .constant("zzzz"), namespace: namespace, onOpenGame: { _ in })
    }
}

#Preview("Idle") {
    @Previewable @Namespace var namespace
    NavigationStack {
        SearchView(viewModel: SearchViewModelPreview(phase: .idle), query: .constant(""), namespace: namespace, onOpenGame: { _ in })
    }
}

#Preview("Error, offline") {
    @Previewable @Namespace var namespace
    NavigationStack {
        SearchView(viewModel: SearchViewModelPreview(phase: .results(.failed(.offline))), query: .constant("hades"), namespace: namespace, onOpenGame: { _ in })
    }
}

#Preview("Loading, light") {
    @Previewable @Namespace var namespace
    NavigationStack {
        SearchView(viewModel: SearchViewModelPreview(phase: .results(.loading)), query: .constant("hades"), namespace: namespace, onOpenGame: { _ in })
    }
    .preferredColorScheme(.light)
}

#Preview("AX5") {
    @Previewable @Namespace var namespace
    NavigationStack {
        SearchView(viewModel: SearchViewModelPreview.filled, query: .constant("hades"), namespace: namespace, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .dynamicTypeSize(.accessibility5)
}
