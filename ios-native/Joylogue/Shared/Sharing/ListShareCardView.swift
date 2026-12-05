import SwiftUI

/// The list share card ("Playing now", "Top rated", a status): a row of covers, then the games
/// with their stars, and the Joylogue wordmark. Always dark, fixed text size.
struct ListShareCardView: View {
    struct Item: Identifiable {
        let entry: BacklogEntry
        let cover: UIImage?
        var id: Int { entry.gameID }
    }

    let list: ShareList
    let items: [Item]

    var body: some View {
        VStack(alignment: .leading, spacing: JLSpacing.medium) {
            Label {
                Text(list.title)
            } icon: {
                Image(systemName: list.systemImage)
                    .foregroundStyle(JLColor.accent)
            }
            .font(JLFont.title)
            .foregroundStyle(JLColor.textPrimary)

            HStack(spacing: JLSpacing.xSmall) {
                ForEach(items) { item in
                    ShareCardCover(image: item.cover)
                        .frame(width: 56, height: 75)
                }
            }

            VStack(alignment: .leading, spacing: JLSpacing.medium) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: JLSpacing.xSmall) {
                        Text(verbatim: "\(index + 1)")
                            .font(JLFont.callout.weight(.bold).monospacedDigit())
                            .foregroundStyle(JLColor.accent)
                            .frame(width: 18, alignment: .leading)
                        Text(verbatim: item.entry.game.name)
                            .font(JLFont.callout)
                            .foregroundStyle(JLColor.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: JLSpacing.xSmall)
                        if let rating = item.entry.rating {
                            StarRatingView(rating: rating, spacing: 1)
                                .font(JLFont.captionSmall)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            ShareCardWordmark()
        }
        .padding(JLSpacing.large)
        .frame(width: ShareCardRenderer.size.width, height: ShareCardRenderer.size.height, alignment: .topLeading)
        .background(JLColor.background)
    }
}

#Preview("List card") {
    ListShareCardView(
        list: .topRated,
        items: ShareList.topRated.games(from: PreviewFixtures.demoBacklog()).map { .init(entry: $0, cover: nil) }
    )
    .environment(\.colorScheme, .dark)
}
