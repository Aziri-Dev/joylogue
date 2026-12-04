import SwiftUI

/// "Because you liked {seed}" (`components/game-recommendation-feature.tsx`): one similar game
/// with landscape artwork (or its cover), its genre and platform, and Add / In backlog. Text sits
/// below the artwork on the surface color, so its contrast never depends on the image.
struct RecommendationCard: View {
    let state: LoadState<HomeRecommendation>
    let isAdding: Bool
    let namespace: Namespace.ID?
    let onOpen: (Game) -> Void
    let onAdd: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        switch state {
        case .loading:
            skeleton
        case .loaded(let content):
            card(content)
        case .empty, .failed:
            EmptyView()
        }
    }

    private func heading(seed: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Because you liked")
                .font(JLFont.callout.weight(.bold))
                .foregroundStyle(JLColor.accent)
            Text(verbatim: seed)
                .font(JLFont.railHeading)
                .foregroundStyle(JLColor.textPrimary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func card(_ content: HomeRecommendation) -> some View {
        let game = content.recommendation.game
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: JLSpacing.xSmall))
            : AnyLayout(HStackLayout(alignment: .center, spacing: JLSpacing.medium))
        return VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            heading(seed: content.seed.name)
            VStack(alignment: .leading, spacing: 0) {
                Button { onOpen(game) } label: {
                    artwork(content.recommendation)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Open \(game.name)"))
                layout {
                    Button { onOpen(game) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(game.name)
                                .font(JLFont.body.weight(.semibold))
                                .foregroundStyle(JLColor.textPrimary)
                            if let metadata = metadata(game) {
                                Text(verbatim: metadata)
                                    .font(JLFont.caption)
                                    .jlSecondaryText()
                            }
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text("Opens game details"))
                    addButton(content)
                }
                .padding(JLSpacing.medium)
            }
            .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.large, style: .continuous))
            .clipShape(.rect(cornerRadius: JLRadius.large, style: .continuous))
        }
        .padding(.horizontal, JLSpacing.medium)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.Home.recommendation)
    }

    @ViewBuilder
    private func artwork(_ recommendation: GameRecommendation) -> some View {
        let view = Color.clear
            .aspectRatio(16 / 9, contentMode: .fit)
            .overlay {
                if let artwork = recommendation.artworkURL {
                    CachedAsyncImage(url: IGDBImage.url(artwork, size: .hd720)) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        coverFallback(recommendation.game)
                    }
                } else {
                    coverFallback(recommendation.game)
                }
            }
            .clipped()
        if let namespace {
            view.matchedTransitionSource(id: recommendation.game.id, in: namespace)
        } else {
            view
        }
    }

    /// The cover blurred behind itself, for games without landscape artwork.
    private func coverFallback(_ game: Game) -> some View {
        ZStack {
            CoverBackdrop(coverURL: game.coverURL)
            GameCoverView(title: game.name, url: game.coverURL, size: .coverBig, cornerRadius: JLRadius.small)
                .padding(.vertical, JLSpacing.medium)
        }
    }

    private func metadata(_ game: Game) -> String? {
        let parts = [game.genres.first, game.platforms.first].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func addButton(_ content: HomeRecommendation) -> some View {
        let name = content.recommendation.game.name
        if content.isTracked {
            Label("In backlog", systemImage: "checkmark")
                .font(JLFont.callout)
                .foregroundStyle(JLColor.textPrimary)
                .frame(minHeight: JLLayout.minTouchTarget)
                .accessibilityLabel(Text("\(name) is in your backlog"))
        } else {
            Button(action: onAdd) {
                if isAdding {
                    ProgressView()
                } else {
                    Label("Add", systemImage: "plus")
                }
            }
            .buttonStyle(.jlPrimary)
            .disabled(isAdding)
            .accessibilityLabel(Text("Add \(name)"))
            .accessibilityIdentifier(A11yID.Home.recommendationAdd)
        }
    }

    private var skeleton: some View {
        VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            Text(verbatim: "Because you liked a game")
                .font(JLFont.railHeading)
            RoundedRectangle(cornerRadius: JLRadius.large, style: .continuous)
                .fill(JLColor.surfaceElevated)
                .aspectRatio(16 / 10, contentMode: .fit)
        }
        .padding(.horizontal, JLSpacing.medium)
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}
