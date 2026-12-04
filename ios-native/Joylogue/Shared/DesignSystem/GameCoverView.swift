import SwiftUI

/// A game cover (plan §3.4): cached image at the right IGDB size, a placeholder with the
/// initial and a controller symbol, continuous corners, a hairline and a soft shadow.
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
                } placeholder: {
                    placeholder
                }
            }
            .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(JLColor.hairline, lineWidth: 1)
            }
            .shadow(color: JLColor.coverScrim.opacity(0.35), radius: 8, y: 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Cover of \(title)"))
            .accessibilityAddTraits(.isImage)
            .accessibilityHidden(!isAccessibilityElement)
    }

    private var placeholder: some View {
        ZStack {
            JLColor.surfaceElevated
            VStack(spacing: JLSpacing.xxSmall) {
                Text(verbatim: String(title.first.map(String.init) ?? "?").uppercased())
                    .font(JLFont.title)
                    .foregroundStyle(JLColor.textSecondary)
                Image(systemName: "gamecontroller")
                    .font(JLFont.caption)
                    .foregroundStyle(JLColor.textTertiary)
            }
            .minimumScaleFactor(0.5)
        }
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
