import SwiftUI

/// "Add your first game": popular starting points, or a search (2+ characters, debounced).
/// Picking a game moves on to "Played it already?".
struct OnboardingFirstGameStep<ViewModel: OnboardingViewModel>: View {
    let viewModel: ViewModel

    @State private var query = ""
    @FocusState private var isSearchFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: JLSpacing.large) {
            VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                Text("Add your first game")
                    .font(JLFont.hero)
                    .foregroundStyle(JLColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Pick one now. You can build the rest of your backlog later.")
                    .font(JLFont.body)
                    .jlSecondaryText()
            }
            searchField
            content
        }
        .task(id: query) { await viewModel.queryChanged(query) }
    }

    private var searchField: some View {
        HStack(spacing: JLSpacing.xSmall) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(JLColor.textSecondary)
                .accessibilityHidden(true)
            // Vertical axis: the field grows with Dynamic Type instead of clipping its text.
            TextField(text: $query, prompt: Text("Search games").foregroundStyle(JLColor.textSecondary), axis: .vertical) {
                Text("Search games")
            }
            .lineLimit(1...3)
            .font(JLFont.body)
            .foregroundStyle(JLColor.textPrimary)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .focused($isSearchFocused)
            .accessibilityIdentifier(A11yID.Onboarding.search)
        }
        .padding(.horizontal, JLSpacing.medium)
        .padding(.vertical, JLSpacing.xSmall)
        .frame(minHeight: JLLayout.minTouchTarget)
        // The text field itself is one line tall: the whole 44 pt box focuses it.
        .contentShape(.rect)
        .onTapGesture { isSearchFocused = true }
        .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: JLRadius.medium, style: .continuous)
                .strokeBorder(JLColor.controlBorder, lineWidth: 1)
        }
    }

    @ViewBuilder
    private var content: some View {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        switch viewModel.results {
        case nil:
            if trimmed.isEmpty {
                startingPoints
            } else {
                message("Type at least two characters.")
            }
        case .loading?:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: JLLayout.minTouchTarget)
                .accessibilityLabel(Text("Loading"))
        case .empty?:
            message("No games found.")
        case .failed(let error)?:
            VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                Text("Unable to load games")
                    .font(JLFont.callout.weight(.semibold))
                    .foregroundStyle(JLColor.textPrimary)
                Text(error.message)
                    .font(JLFont.callout)
                    .jlSecondaryText()
            }
            .accessibilityElement(children: .combine)
        case .loaded(let games)?:
            VStack(spacing: JLSpacing.xSmall) {
                ForEach(games) { game in
                    GameListRow(
                        game: game,
                        caption: caption(game),
                        namespace: nil,
                        identifier: A11yID.Onboarding.result(game.id),
                        onOpen: { viewModel.select(game) }
                    )
                    .padding(.horizontal, JLSpacing.medium)
                    .padding(.vertical, JLSpacing.xxSmall)
                    .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
                }
            }
        }
    }

    private func message(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(JLFont.callout)
            .jlSecondaryText()
    }

    private func caption(_ game: Game) -> Text? {
        let year = game.releaseDate?.formatted(Date.FormatStyle(timeZone: .gmt).year())
        let parts = [year, game.platforms.first].compactMap(\.self)
        return parts.isEmpty ? nil : Text(verbatim: parts.joined(separator: " · "))
    }

    /// "Popular starting points": six covers in a non-lazy grid (3 → 2 → 1 columns).
    private var startingPoints: some View {
        let perRow = dynamicTypeSize.isAccessibilitySize ? 1 : 3
        let games = viewModel.startingPoints
        let rows = stride(from: 0, to: games.count, by: perRow).map { Array(games[$0..<min($0 + perRow, games.count)]) }
        return VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            Text("Popular starting points")
                .jlRailHeading()
                .foregroundStyle(JLColor.textPrimary)
            Grid(alignment: .topLeading, horizontalSpacing: JLSpacing.medium, verticalSpacing: JLSpacing.medium) {
                ForEach(rows, id: \.first?.id) { row in
                    GridRow(alignment: .top) {
                        ForEach(row) { game in
                            startingPoint(game)
                        }
                    }
                }
            }
        }
    }

    private func startingPoint(_ game: Game) -> some View {
        Button { viewModel.select(game) } label: {
            VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                GameCoverView(title: game.name, url: game.coverURL, size: .coverBig, cornerRadius: JLRadius.medium)
                    .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? 120 : .infinity)
                Text(game.name)
                    .font(JLFont.callout.weight(.semibold))
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Adds it as your first game"))
        .accessibilityIdentifier(A11yID.Onboarding.startingPoint(game.id))
    }
}
