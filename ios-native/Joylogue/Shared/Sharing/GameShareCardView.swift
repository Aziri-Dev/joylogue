import SwiftUI

/// The game share card (rendered by `ShareCardRenderer`, never shown live): the cover over its
/// blurred artwork, the title, status, stars and source, and the Joylogue wordmark. Always dark
/// and at a fixed text size, so every shared image looks the same.
struct GameShareCardView: View {
    let game: Game
    let cover: UIImage?
    let status: BacklogStatus?
    let rating: Rating?
    let source: GameSource?

    var body: some View {
        ZStack {
            JLColor.background
            if let cover {
                Image(uiImage: cover)
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 28)
                    .opacity(0.5)
            }
            LinearGradient(colors: [.clear, JLColor.background], startPoint: .top, endPoint: .bottom)
            VStack(spacing: JLSpacing.medium) {
                ShareCardCover(image: cover)
                    .frame(width: 156, height: 208)
                VStack(spacing: JLSpacing.xSmall) {
                    Text(verbatim: game.name)
                        .font(JLFont.title)
                        .foregroundStyle(JLColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    HStack(spacing: JLSpacing.xSmall) {
                        if let status { StatusPill(status: status) }
                        if let rating { StarRatingView(rating: rating, spacing: 2).font(JLFont.caption) }
                    }
                    if let source {
                        Label {
                            Text("Saved from \(source.name)")
                        } icon: {
                            Image(systemName: "link")
                        }
                        .font(JLFont.captionSmall)
                        .foregroundStyle(JLColor.textSecondary)
                    }
                }
                Spacer(minLength: 0)
                ShareCardWordmark()
            }
            .padding(JLSpacing.large)
        }
        .frame(width: ShareCardRenderer.size.width, height: ShareCardRenderer.size.height)
        .clipped()
    }
}

/// A cover image, or the controller placeholder when there is no artwork.
struct ShareCardCover: View {
    let image: UIImage?

    var body: some View {
        ZStack {
            JLColor.surfaceElevated
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "gamecontroller.fill")
                    .font(JLFont.title)
                    .foregroundStyle(JLColor.textTertiary)
            }
        }
        .clipShape(.rect(cornerRadius: JLRadius.small, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: JLRadius.small, style: .continuous)
                .strokeBorder(JLColor.hairline, lineWidth: 1)
        }
    }
}

/// "Joylogue" with the controller glyph, at the bottom of every card.
struct ShareCardWordmark: View {
    var body: some View {
        HStack(spacing: JLSpacing.xSmall) {
            Image(systemName: "gamecontroller.fill")
                .foregroundStyle(JLColor.accent)
            Text(verbatim: "Joylogue")
                .foregroundStyle(JLColor.textPrimary)
        }
        .font(JLFont.callout.weight(.bold))
    }
}

#Preview("Game card") {
    GameShareCardView(
        game: PreviewFixtures.hades,
        cover: nil,
        status: .completed,
        rating: Rating(4.5),
        source: SourceClassifier.source(for: URL(string: "https://www.youtube.com/watch?v=91t0ha9x0AE"))
    )
    .environment(\.colorScheme, .dark)
}
