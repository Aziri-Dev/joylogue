import SwiftUI

/// "Rate game" sheet (`app/rating.tsx`): the game, "How was it?", the half-star control, and
/// "Remove rating" when a rating is stored. Save writes the picked rating and closes the sheet.
///
/// Reference feature (AGENTS.md §11): view generic over its view-model protocol, `LoadState`
/// driving every state, tokens only, localized labels, identifiers on every control, previews
/// for filled, empty, error and AX5.
struct RatingSheet<ViewModel: RatingViewModel>: View {
    @State private var viewModel: ViewModel
    @Environment(\.dismiss) private var dismiss
    /// Opens fully so every action is on screen; can be dragged down to medium.
    @State private var detent: PresentationDetent = .large

    init(viewModel: ViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(JLColor.background)
                .navigationTitle("Rate game")
                .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .task { await viewModel.load() }
        .hapticFeedback(viewModel.haptic)
        .accessibilityIdentifier(A11yID.Rating.sheet)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .accessibilityLabel(Text("Loading"))
        case .empty:
            ErrorStateView(error: .notFound)
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .loaded(let screen):
            loaded(screen)
        }
    }

    private func loaded(_ screen: RatingScreen) -> some View {
        ScrollView {
            VStack(spacing: JLSpacing.large) {
                RatingGameHeader(game: screen.game)
                Text("How was it?")
                    .font(JLFont.title)
                    .foregroundStyle(JLColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                HalfStarRatingControl(rating: $viewModel.selection, isEnabled: !viewModel.isSaving)
                actions
            }
            .padding(JLSpacing.large)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
    }

    /// Save, Remove rating and Cancel live in the content rather than the sheet's toolbar: glass
    /// toolbar text buttons fail the contrast and Dynamic Type audits.
    private var actions: some View {
        VStack(spacing: JLSpacing.xSmall) {
            Button {
                Task { if await viewModel.save() { dismiss() } }
            } label: {
                Text("Save").frame(maxWidth: .infinity)
            }
            .buttonStyle(.jlPrimary)
            .disabled(!viewModel.canSave)
            .accessibilityIdentifier(A11yID.Rating.done)

            if viewModel.canRemove {
                Button("Remove rating", role: .destructive) {
                    Task { if await viewModel.removeRating() { dismiss() } }
                }
                .buttonStyle(.jlSecondary)
                .accessibilityIdentifier(A11yID.Rating.remove)
            }

            Button("Cancel", role: .cancel) { dismiss() }
                .buttonStyle(.jlSecondary)
                .accessibilityIdentifier(A11yID.Rating.cancel)
        }
        .frame(maxWidth: 340)
        .padding(.top, JLSpacing.xSmall)
    }
}

/// Small cover and the title, read as one element.
private struct RatingGameHeader: View {
    let game: Game
    @ScaledMetric(relativeTo: .title3) private var coverWidth: CGFloat = 56

    var body: some View {
        HStack(spacing: JLSpacing.medium) {
            GameCoverView(title: game.name, url: game.coverURL, size: .coverSmall, cornerRadius: JLRadius.small)
                .frame(width: min(coverWidth, 96))
            Text(game.name)
                .font(JLFont.railHeading)
                .foregroundStyle(JLColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Rated") {
    Color.clear.sheet(isPresented: .constant(true)) {
        RatingSheet(viewModel: RatingViewModelPreview.rated(3.5))
    }
    .environment(\.imagePipeline, .disabled)
}

#Preview("Unrated, light") {
    Color.clear.sheet(isPresented: .constant(true)) {
        RatingSheet(viewModel: RatingViewModelPreview.unrated)
    }
    .environment(\.imagePipeline, .disabled)
    .preferredColorScheme(.light)
}

#Preview("Empty (removed)") {
    Color.clear.sheet(isPresented: .constant(true)) {
        RatingSheet(viewModel: RatingViewModelPreview(state: .empty))
    }
}

#Preview("Error") {
    Color.clear.sheet(isPresented: .constant(true)) {
        RatingSheet(viewModel: RatingViewModelPreview(state: .failed(.server)))
    }
}

#Preview("AX5") {
    Color.clear.sheet(isPresented: .constant(true)) {
        RatingSheet(viewModel: RatingViewModelPreview.rated(4.5))
    }
    .environment(\.imagePipeline, .disabled)
    .dynamicTypeSize(.accessibility5)
}
