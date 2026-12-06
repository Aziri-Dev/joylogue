import SwiftUI

/// Game detail (`components/game-detail-screen.tsx`): blurred hero with cover, stars, title and
/// the Save button or status menu; then source, progress, details, description and
/// "Remove from backlog". Zooms in from the cover that opened it.
struct GameDetailView<ViewModel: GameDetailViewModel>: View {
    @State private var viewModel: ViewModel
    let namespace: Namespace.ID?
    let onOpenProgress: (Int) -> Void
    let onOpenRating: (Int) -> Void
    let onRemoved: () -> Void

    @State private var isConfirmingRemoval = false
    @State private var screenshotSelection: ScreenshotSelection?
    @Namespace private var screenshotZoom

    init(
        viewModel: ViewModel,
        namespace: Namespace.ID?,
        onOpenProgress: @escaping (Int) -> Void,
        onOpenRating: @escaping (Int) -> Void,
        onRemoved: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.namespace = namespace
        self.onOpenProgress = onOpenProgress
        self.onOpenRating = onOpenRating
        self.onRemoved = onRemoved
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JLColor.background)
            .navigationTitle(Text(verbatim: viewModel.state.value?.detail.game.name ?? viewModel.preview?.name ?? ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .jlZoomDestination(id: viewModel.gameID, in: namespace)
            .task { await viewModel.load() }
            .task { await viewModel.observeLibrary() }
            .task(id: viewModel.shareKey) { await viewModel.prepareShareCard() }
            .hapticFeedback(viewModel.haptic)
            .accessibilityIdentifier(A11yID.GameDetail.screen)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ScrollView {
                VStack(spacing: JLSpacing.large) {
                    GameDetailHero(game: viewModel.preview, entry: nil) { EmptyView() }
                    GameDetailSkeleton()
                }
            }
            .jlHeroScrollEdge()
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .empty:
            ErrorStateView(error: .notFound)
        case .loaded(let screen):
            loaded(screen)
        }
    }

    private func loaded(_ screen: GameDetailScreen) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: JLSpacing.large) {
                GameDetailHero(game: screen.detail.game, entry: screen.entry) {
                    actions(screen)
                }
                VStack(alignment: .leading, spacing: JLSpacing.large) {
                    if let entry = screen.entry {
                        if let source = SourceClassifier.source(for: entry.sourceURL) {
                            GameSourceRow(source: source)
                        }
                        GameProgressSection(entry: entry) { onOpenProgress(viewModel.gameID) }
                    }
                    if let playtime = screen.detail.playtime {
                        GamePlaytimeSection(playtime: playtime)
                    }
                    GameDetailsSection(detail: screen.detail)
                    GameLinksSection(links: GameWebsiteLink.links(for: screen.detail.websites))
                    if let summary = screen.detail.game.summary, !summary.isEmpty {
                        GameDescriptionSection(summary: summary)
                    }
                }
                .padding(.horizontal, JLSpacing.medium)
                .frame(maxWidth: JLLayout.maxContentWidth)
                .frame(maxWidth: .infinity)

                // Full-bleed rail; its own content margins line it up with the sections.
                GameScreenshotsSection(screenshots: screen.detail.screenshots, onOpen: { screenshotSelection = ScreenshotSelection(index: $0) }, namespace: screenshotZoom)
                    .frame(maxWidth: JLLayout.maxContentWidth)
                    .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: JLSpacing.large) {
                    if let trailerURL = screen.detail.trailerURL {
                        GameTrailerSection(trailerURL: trailerURL, videoID: screen.detail.trailerVideoID)
                    }
                    if screen.entry != nil {
                        removeButton(name: screen.detail.game.name)
                    }
                }
                .padding(.horizontal, JLSpacing.medium)
                .frame(maxWidth: JLLayout.maxContentWidth)
                .frame(maxWidth: .infinity)
            }
            .padding(.bottom, JLSpacing.xLarge)
        }
        .jlHeroScrollEdge()
        .fullScreenCover(item: $screenshotSelection) { selection in
            ScreenshotViewer(screenshots: screen.detail.screenshots, gameName: screen.detail.game.name, startIndex: selection.index)
                .jlZoomDestination(id: selection.index, in: screenshotZoom)
        }
    }

    @ViewBuilder
    private func actions(_ screen: GameDetailScreen) -> some View {
        if let entry = screen.entry {
            StatusMenuButton(status: entry.status, isDisabled: viewModel.isSaving) { status in
                Task { await viewModel.setStatus(status) }
            }
        } else {
            Button {
                Task { await viewModel.save() }
            } label: {
                Group {
                    if viewModel.isSaving {
                        ProgressView()
                    } else {
                        Label("Save to backlog", systemImage: "plus")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.jlPrimary)
            .disabled(viewModel.isSaving)
            .accessibilityIdentifier(A11yID.GameDetail.saveButton)
        }
    }

    private func removeButton(name: String) -> some View {
        Button(role: .destructive) {
            isConfirmingRemoval = true
        } label: {
            Label("Remove from backlog", systemImage: "trash")
                .font(JLFont.callout)
                .foregroundStyle(JLColor.danger)
                .frame(maxWidth: .infinity, minHeight: JLLayout.minTouchTarget)
                .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: JLRadius.medium, style: .continuous)
                        .strokeBorder(JLColor.controlBorder, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isSaving)
        .accessibilityIdentifier(A11yID.GameDetail.removeButton)
        .confirmationDialog(Text("Remove \(name)?"), isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Remove from backlog", role: .destructive) {
                Task {
                    if await viewModel.remove() { onRemoved() }
                }
            }
            .accessibilityIdentifier(A11yID.GameDetail.confirmRemove)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its status, progress and rating will be deleted.")
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if let card = viewModel.shareCard {
            ToolbarItem(placement: .topBarTrailing) {
                ShareCardLink(card: card, label: "Share game card")
                    .accessibilityIdentifier(A11yID.GameDetail.shareButton)
            }
        }
        if let entry = viewModel.state.value?.entry {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    onOpenRating(viewModel.gameID)
                } label: {
                    Label("Rate", systemImage: entry.rating == nil ? "star" : "star.fill")
                }
                .accessibilityLabel(Text("Rate \(entry.game.name)"))
                .accessibilityHint(Text("Opens the game rating control"))
                .accessibilityIdentifier(A11yID.GameDetail.rateButton)
            }
        }
    }
}

#Preview("Saved") {
    NavigationStack {
        GameDetailView(viewModel: GameDetailViewModelPreview.saved, namespace: nil, onOpenProgress: { _ in }, onOpenRating: { _ in }, onRemoved: {})
    }
    .environment(\.imagePipeline, .disabled)
}

#Preview("Not saved, light") {
    NavigationStack {
        GameDetailView(viewModel: GameDetailViewModelPreview.notSaved, namespace: nil, onOpenProgress: { _ in }, onOpenRating: { _ in }, onRemoved: {})
    }
    .environment(\.imagePipeline, .disabled)
    .preferredColorScheme(.light)
}

#Preview("Loading") {
    NavigationStack {
        GameDetailView(viewModel: GameDetailViewModelPreview(state: .loading), namespace: nil, onOpenProgress: { _ in }, onOpenRating: { _ in }, onRemoved: {})
    }
}

#Preview("Empty (not found)") {
    NavigationStack {
        GameDetailView(viewModel: GameDetailViewModelPreview(state: .empty), namespace: nil, onOpenProgress: { _ in }, onOpenRating: { _ in }, onRemoved: {})
    }
}

#Preview("Error") {
    NavigationStack {
        GameDetailView(viewModel: GameDetailViewModelPreview(state: .failed(.offline)), namespace: nil, onOpenProgress: { _ in }, onOpenRating: { _ in }, onRemoved: {})
    }
}

#Preview("AX5") {
    NavigationStack {
        GameDetailView(viewModel: GameDetailViewModelPreview.saved, namespace: nil, onOpenProgress: { _ in }, onOpenRating: { _ in }, onRemoved: {})
    }
    .environment(\.imagePipeline, .disabled)
    .dynamicTypeSize(.accessibility5)
}
