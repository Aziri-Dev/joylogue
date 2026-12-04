import SwiftUI

/// Blurred cover backdrop (extended under the navigation bar with `backgroundExtensionEffect`),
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

    /// The cover, heavily blurred, under a background-colored veil so text keeps its contrast
    /// over any artwork (plan §3.1).
    private var backdrop: some View {
        ZStack {
            JLColor.surfaceElevated
            CachedAsyncImage(url: IGDBImage.url(game?.coverURL, size: .coverSmall)) { image in
                image.resizable().scaledToFill().blur(radius: 30)
            } placeholder: {
                Color.clear
            }
            LinearGradient(
                colors: [JLColor.background.opacity(0.78), JLColor.background],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .clipped()
        .backgroundExtensionEffect()
        .ignoresSafeArea(edges: .top)
        .accessibilityHidden(true)
    }
}
