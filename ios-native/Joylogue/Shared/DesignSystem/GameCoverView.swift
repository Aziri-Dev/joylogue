import SwiftUI

/// A game cover (plan §3.4): cached image at the right IGDB size, a placeholder with a
/// controller symbol, continuous corners, a hairline (on artwork) and a soft shadow.
///
/// Hidden from VoiceOver by default because a title is always next to it; pass
/// `isAccessibilityElement: true` for a standalone cover ("Cover of Hades").
struct GameCoverView: View {
    let title: String
    let url: URL?
    var size: IGDBImage.Size = .coverBig2x
    var cornerRadius: CGFloat = JLRadius.coverMin
    var isAccessibilityElement = false

    var body: some View {
        Color.clear
            .aspectRatio(3 / 4, contentMode: .fit)
            .overlay {
                CachedAsyncImage(url: IGDBImage.url(url, size: size)) { image in
                    image.resizable().scaledToFill()
                        .overlay {
                            // The hairline separates artwork from the background; the
                            // placeholder doesn't need it.
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(JLColor.hairline, lineWidth: 1)
                        }
                } placeholder: {
                    placeholder
                }
            }
            .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
            .shadow(color: JLColor.coverScrim.opacity(0.35), radius: 8, y: 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Cover of \(title)"))
            .accessibilityAddTraits(.isImage)
            .accessibilityHidden(!isAccessibilityElement)
    }

    /// A controller glyph sized to the cover. Deliberately no text: a decorative letter would be
    /// text that can't follow Dynamic Type.
    private var placeholder: some View {
        GeometryReader { proxy in
            ZStack {
                JLColor.surfaceElevated
                Image(systemName: "gamecontroller.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(JLColor.textSecondary)
                    .frame(width: proxy.size.width * 0.36)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview("Covers") {
    HStack(spacing: JLSpacing.medium) {
        GameCoverView(title: "Hades", url: PreviewFixtures.hades.coverURL).frame(width: 120)
        GameCoverView(title: "Unknown", url: nil).frame(width: 120)
    }
    .padding()
    .background(JLColor.background)
    .environment(\.imagePipeline, .disabled)
}
