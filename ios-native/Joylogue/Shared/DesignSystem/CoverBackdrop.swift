import SwiftUI

/// The cover, heavily blurred, under a background-colored veil so text keeps its contrast over any
/// artwork (plan §3.1). With Reduce Transparency the artwork is left out and only the opaque
/// surface and veil remain.
///
/// As a hero backdrop (`extendsUnderTopBar`, inside a `jlHeroScrollEdge()` scroll view) it grows
/// upward behind the status and navigation bars and fades in from the top of the screen like
/// Expo's masked backdrop, so there is no seam where the bar ends. Elsewhere (a card fallback) it
/// fills its frame.
struct CoverBackdrop: View {
    let coverURL: URL?
    var extendsUnderTopBar = false

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.heroTopExtension) private var heroTopExtension

    private var topExtension: CGFloat { extendsUnderTopBar ? heroTopExtension : 0 }

    var body: some View {
        ZStack {
            JLColor.surfaceElevated
            if !reduceTransparency {
                CachedAsyncImage(url: IGDBImage.url(coverURL, size: .coverSmall)) { image in
                    image.resizable().scaledToFill().blur(radius: 30)
                } placeholder: {
                    Color.clear
                }
            }
            veil
        }
        .clipped()
        .padding(.top, -topExtension)
        .accessibilityHidden(true)
    }

    /// Hero: opaque at the top of the screen, the 78% veil through the middle (where text sits),
    /// opaque again at the bottom so the backdrop melts into the page. Card: 78% → opaque.
    @ViewBuilder
    private var veil: some View {
        if extendsUnderTopBar {
            LinearGradient(
                stops: [
                    .init(color: JLColor.background, location: 0),
                    .init(color: JLColor.background.opacity(0.78), location: 0.24),
                    .init(color: JLColor.background.opacity(0.78), location: 0.68),
                    .init(color: JLColor.background, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            LinearGradient(
                colors: [JLColor.background.opacity(0.78), JLColor.background],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}
