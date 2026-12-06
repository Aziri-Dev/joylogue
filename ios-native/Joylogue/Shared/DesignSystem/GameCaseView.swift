import SwiftUI

/// A cover as a physical game case (`components/game-case-shelf-row.tsx`): a dark case body, a
/// metallic spine on the left, the artwork in the front sleeve with a light catch along its left
/// edge, a hairline bevel and a drop shadow. 2:3 like a real case. Decorative (hidden from
/// VoiceOver): the button around it names the game.
struct GameCaseView: View {
    let title: String
    let url: URL?

    var body: some View {
        Self.caseBody
            .aspectRatio(2 / 3, contentMode: .fit)
            .overlay(alignment: .leading) {
                LinearGradient(
                    stops: [
                        .init(color: Self.rgb(0x505659), location: 0),
                        .init(color: Self.rgb(0x171B1D), location: 0.35),
                        .init(color: Self.rgb(0x343A3D), location: 0.8),
                        .init(color: Self.rgb(0x111315), location: 1),
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 5)
                .padding(.vertical, 1)
            }
            .overlay {
                front.padding(EdgeInsets(top: 1, leading: 5, bottom: 2, trailing: 1))
            }
            .clipShape(.rect(cornerRadius: 4, style: .continuous))
            .shadow(color: .black.opacity(0.55), radius: 3.5, x: 3, y: 5)
            .accessibilityHidden(true)
    }

    private var front: some View {
        Color.clear
            .overlay {
                CachedAsyncImage(url: IGDBImage.url(url, size: .coverBig)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    placeholder
                }
            }
            .overlay(alignment: .leading) {
                // The sleeve's edge catching the light.
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.22), location: 0),
                        .init(color: .white.opacity(0), location: 0.25),
                        .init(color: .black.opacity(0.16), location: 1),
                    ],
                    startPoint: .topLeading,
                    endPoint: UnitPoint(x: 1, y: 0.15)
                )
                .frame(width: 12)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.42), .white.opacity(0.2), .black.opacity(0.35), .black.opacity(0.5)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.5
                    )
            }
            .clipShape(.rect(cornerRadius: 2, style: .continuous))
    }

    /// The controller glyph of `GameCoverView` (no text: it can't follow Dynamic Type).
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
    }

    private static let caseBody = rgb(0x161A1C)

    static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

#Preview("Cases") {
    VStack(spacing: 0) {
        HStack(alignment: .bottom, spacing: 12) {
            GameCaseView(title: "Hades", url: PreviewFixtures.hades.coverURL).frame(width: 96)
            GameCaseView(title: "Unknown", url: nil).frame(width: 96)
        }
        ShelfLedge()
    }
    .padding()
    .background(JLColor.background)
    .environment(\.imagePipeline, .disabled)
}
