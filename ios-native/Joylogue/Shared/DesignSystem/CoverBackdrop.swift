import SwiftUI

/// The cover, heavily blurred, under a background-colored veil so text keeps its contrast over any
/// artwork (plan §3.1). Extended under the navigation bar with `backgroundExtensionEffect`.
/// Used behind the detail hero and Tonight's Pick. With Reduce Transparency the artwork is left
/// out and only the opaque surface and veil remain.
struct CoverBackdrop: View {
    let coverURL: URL?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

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
