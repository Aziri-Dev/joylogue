import SwiftUI
import TipKit

/// A status collection (`status/[status].tsx`): search, Grid or Shelf, rating and source filters,
/// sort, Edit mode with delete, swipe-to-delete (Shelf) and a context menu on covers to change
/// the status. Every gesture has a tap alternative: Edit mode for swipe, the detail status menu
/// for the long-press menu.
struct StatusCollectionView<ViewModel: StatusCollectionViewModel>: View {
    @State private var viewModel: ViewModel
    let namespace: Namespace.ID?
    let onOpenGame: (Game) -> Void

    @State private var editMode: EditMode = .inactive
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(viewModel: ViewModel, namespace: Namespace.ID?, onOpenGame: @escaping (Game) -> Void) {
        self.viewModel = viewModel
        self.namespace = namespace
        self.onOpenGame = onOpenGame
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JLColor.background)
            .navigationTitle(Text(viewModel.title))
            .searchable(
                text: $viewModel.searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text("Search \(String(localized: viewModel.title))")
            )
            .toolbar { toolbar }
            .environment(\.editMode, $editMode)
            .task { await viewModel.load() }
            .task { await viewModel.observeLibrary() }
            .task(id: viewModel.state.value?.visible) { await viewModel.prepareShareCard() }
            .hapticFeedback(viewModel.haptic)
            .onChange(of: viewModel.state.value?.total ?? 0) { _, total in
                if total == 0 { editMode = .inactive }
            }
            .accessibilityIdentifier(A11yID.Collection.screen)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .accessibilityLabel(Text("Loading"))
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .empty:
            StateView(
                title: "No games here yet",
                message: viewModel.status == nil
                    ? "Save your first game to start your library."
                    : "Change a game’s status and it will appear here.",
                systemImage: viewModel.status?.systemImage ?? "bookmark",
                iconColor: JLColor.accent
            ) { EmptyView() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11yID.Collection.emptyState)
        case .loaded(let content) where content.visible.isEmpty:
            noMatches
        case .loaded(let content):
            switch viewModel.layout {
            case .grid: grid(content.visible)
            case .shelf: shelf(content.visible)
            }
        }
    }

    @ViewBuilder
    private var noMatches: some View {
        if !viewModel.searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            StateView(
                title: "No matching games",
                message: "Try searching with a different title.",
                systemImage: "magnifyingglass",
                iconColor: JLColor.accent
            ) { EmptyView() }
        } else {
            StateView(
                title: "No games match these filters",
                message: "Try another filter to see more games.",
                systemImage: "line.3.horizontal.decrease.circle",
                iconColor: JLColor.accent
            ) {
                Button("Reset filters") { viewModel.filters = CollectionFilters() }
                    .buttonStyle(.jlPrimary)
            }
        }
    }

    // MARK: - Grid

    private var columnCount: Int {
        if dynamicTypeSize >= .accessibility3 { return 1 }
        if dynamicTypeSize >= .xxxLarge { return 2 }
        return 3
    }

    /// A non-lazy `Grid` of `columnCount` columns. Lazy grids keep the row heights they measured
    /// first, so their text can't grow with Dynamic Type (the audit reports it); a backlog is
    /// small enough to lay out eagerly, and covers still load on appear.
    private func grid(_ entries: [BacklogEntry]) -> some View {
        let columns = columnCount
        let rows = stride(from: 0, to: entries.count, by: columns).map { Array(entries[$0..<min($0 + columns, entries.count)]) }
        return ScrollView {
            // TipKit: covers have a context menu for changing the status (plan §2.6).
            TipView(StatusMenuTip())
                .tint(JLColor.accent)
                .padding(.horizontal, JLSpacing.medium)
                .padding(.top, JLSpacing.xSmall)
            Grid(alignment: .topLeading, horizontalSpacing: JLSpacing.medium, verticalSpacing: JLSpacing.large) {
                ForEach(rows, id: \.first?.id) { row in
                    GridRow(alignment: .top) {
                        ForEach(row) { entry in
                            gridItem(entry)
                        }
                        ForEach(row.count..<columns, id: \.self) { _ in
                            Color.clear.gridCellUnsizedAxes(.vertical)
                        }
                    }
                }
            }
            .padding(JLSpacing.medium)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
    }

    private func gridItem(_ entry: BacklogEntry) -> some View {
                    CollectionGridItem(
                        entry: entry,
                        showsStatus: viewModel.status == nil,
                        isEditing: editMode.isEditing,
                        namespace: namespace,
                        onOpen: { onOpenGame(entry.game) },
                        onRemove: { Task { await viewModel.remove(gameID: entry.gameID) } },
                        onSetStatus: { status in Task { await viewModel.setStatus(status, gameID: entry.gameID) } }
                    )
    }

    // MARK: - Shelf

    private func shelf(_ entries: [BacklogEntry]) -> some View {
        List {
            ForEach(entries) { entry in
                ShelfRow(entry: entry, showsStatus: viewModel.status == nil, namespace: namespace) {
                    onOpenGame(entry.game)
                }
                .listRowBackground(JLColor.surface)
                .contextMenu { CollectionItemMenu(entry: entry, onSetStatus: { status in
                    Task { await viewModel.setStatus(status, gameID: entry.gameID) }
                }, onRemove: {
                    Task { await viewModel.remove(gameID: entry.gameID) }
                }) }
            }
            .onDelete { offsets in
                let ids = offsets.map { entries[$0].gameID }
                Task {
                    for id in ids { await viewModel.remove(gameID: id) }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if let card = viewModel.shareCard, editMode != .active {
            ToolbarItem(placement: .topBarTrailing) {
                ShareCardLink(card: card, label: "Share list card")
                    .accessibilityIdentifier(A11yID.Collection.shareButton)
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Menu {
                Picker(selection: $viewModel.layout) {
                    ForEach(CollectionLayout.allCases) { layout in
                        Label {
                            Text(layout.label)
                        } icon: {
                            Image(systemName: layout.systemImage)
                        }
                        .tag(layout)
                    }
                } label: {
                    Text("Collection view")
                }
                .pickerStyle(.inline)
            } label: {
                Label("Collection view", systemImage: viewModel.layout.systemImage)
            }
            .accessibilityValue(Text(viewModel.layout.label))
            .accessibilityIdentifier(A11yID.Collection.viewMenu)

            Menu {
                Picker(selection: $viewModel.filters.rating) {
                    ForEach(CollectionFilters.RatingFilter.allCases) { Text($0.label).tag($0) }
                } label: {
                    Text("Rating")
                }
                .pickerStyle(.menu)
                Picker(selection: $viewModel.filters.source) {
                    Text("All sources").tag(GameSourceKind?.none)
                    ForEach(GameSourceKind.allCases) { Text($0.label).tag(Optional($0)) }
                } label: {
                    Text("Source")
                }
                .pickerStyle(.menu)
                Picker(selection: $viewModel.filters.sort) {
                    ForEach(CollectionFilters.Sort.allCases) { Text($0.label).tag($0) }
                } label: {
                    Text("Sort by")
                }
                .pickerStyle(.menu)
            } label: {
                Label(
                    "\(String(localized: viewModel.title)) filters",
                    systemImage: viewModel.filters.isFiltering
                        ? "line.3.horizontal.decrease.circle.fill"
                        : "line.3.horizontal.decrease.circle"
                )
            }
            .accessibilityValue(viewModel.filters.isFiltering ? Text("Filters active") : Text("No filters"))
            .accessibilityIdentifier(A11yID.Collection.filterMenu)

            if (viewModel.state.value?.total ?? 0) > 0 {
                EditButton()
                    .accessibilityIdentifier(A11yID.Collection.editButton)
            }
        }
    }
}

/// Change status (a `Picker` with a check on the current one) and Remove.
struct CollectionItemMenu: View {
    let entry: BacklogEntry
    let onSetStatus: @MainActor (BacklogStatus) -> Void
    let onRemove: () -> Void

    var body: some View {
        Picker(selection: Binding(get: { entry.status }, set: { onSetStatus($0) })) {
            ForEach(BacklogStatus.allCases) { status in
                Label {
                    Text(status.label)
                } icon: {
                    Image(systemName: status.systemImage)
                }
                .tag(status)
            }
        } label: {
            Text("Update status")
        }
        .pickerStyle(.inline)
        Button("Remove from backlog", systemImage: "trash", role: .destructive, action: onRemove)
    }
}

#Preview("Grid") {
    NavigationStack {
        StatusCollectionView(viewModel: StatusCollectionViewModelPreview.demo(nil), namespace: nil, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
}

#Preview("Shelf, light") {
    NavigationStack {
        StatusCollectionView(viewModel: StatusCollectionViewModelPreview.demo(.completed, layout: .shelf), namespace: nil, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .preferredColorScheme(.light)
}

#Preview("Empty") {
    NavigationStack {
        StatusCollectionView(viewModel: StatusCollectionViewModelPreview(status: .shelved, state: .empty), namespace: nil, onOpenGame: { _ in })
    }
}

#Preview("Error") {
    NavigationStack {
        StatusCollectionView(viewModel: StatusCollectionViewModelPreview(status: .playing, state: .failed(.server)), namespace: nil, onOpenGame: { _ in })
    }
}

#Preview("AX5") {
    NavigationStack {
        StatusCollectionView(viewModel: StatusCollectionViewModelPreview.demo(nil), namespace: nil, onOpenGame: { _ in })
    }
    .environment(\.imagePipeline, .disabled)
    .dynamicTypeSize(.accessibility5)
}
