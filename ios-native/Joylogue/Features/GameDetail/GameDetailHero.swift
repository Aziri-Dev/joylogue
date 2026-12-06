import SwiftUI

/// Blurred cover backdrop (reaching behind the navigation bar, see `jlHeroScrollEdge()`),
/// the cover, stars when rated, the title and the action area.
struct GameDetailHero<Actions: View>: View {
    let game: Game?
    let entry: BacklogEntry?
    @ViewBuilder let actions: Actions

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: JLSpacing.medium) {
            GameCoverView(title: game?.name ?? "", url: game?.coverURL, cornerRadius: JLRadius.coverMax)
                .containerRelativeFrame(.horizontal) { width, _ in
                    let factor = dynamicTypeSize.isAccessibilitySize ? 0.36 : 0.56
                    return min(max(width * factor, 120), 252)
                }
            if let rating = entry?.rating {
                StarRatingView(rating: rating)
                    .font(JLFont.railHeading)
            }
            if let game {
                Text(game.name)
                    .font(JLFont.hero)
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
            }
            actions
                .frame(maxWidth: 420)
        }
        .padding(.horizontal, JLSpacing.medium)
        .padding(.top, JLSpacing.medium)
        .padding(.bottom, JLSpacing.large)
        .frame(maxWidth: .infinity)
        .background {
            backdrop
        }
    }

    private var backdrop: some View {
        CoverBackdrop(coverURL: game?.coverURL, extendsUnderTopBar: true)
    }
}
