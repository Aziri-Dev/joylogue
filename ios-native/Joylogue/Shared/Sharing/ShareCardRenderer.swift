import SwiftUI

/// Renders share cards to PNG with `ImageRenderer` (plan §2.6). Covers are loaded first through
/// the image pipeline (`ImageRenderer` can't wait for async images); under `-stubNetwork` the
/// pipeline is disabled and the cards show the placeholder.
@MainActor
struct ShareCardRenderer {
    /// Card size in points (4:5), rendered at 3× (1080 × 1350 px).
    static let size = CGSize(width: 360, height: 450)
    static let scale: CGFloat = 3

    let imagePipeline: ImagePipeline

    /// The game card. `entry` adds the status, rating and source when the game is saved.
    func gameCard(game: Game, entry: BacklogEntry?) async -> ShareCard? {
        let cover = await cover(for: game.coverURL)
        let view = GameShareCardView(
            game: game,
            cover: cover,
            status: entry?.status,
            rating: entry?.rating,
            source: SourceClassifier.source(for: entry?.sourceURL)
        )
        let link = DeepLink.game(id: game.id).url
        guard let data = render(view) else { return nil }
        return ShareCard(
            title: game.name,
            message: String(localized: "\(game.name) is on my Joylogue backlog. \(link.absoluteString)"),
            link: link,
            pngData: data
        )
    }

    /// The list card, or `nil` when the list has no games.
    func listCard(_ list: ShareList, entries: [BacklogEntry]) async -> ShareCard? {
        let games = list.games(from: entries)
        guard !games.isEmpty else { return nil }
        var items: [ListShareCardView.Item] = []
        for entry in games {
            items.append(.init(entry: entry, cover: await cover(for: entry.game.coverURL)))
        }
        let link = list.deepLink.url
        let title = String(localized: list.title)
        guard let data = render(ListShareCardView(list: list, items: items)) else { return nil }
        return ShareCard(
            title: title,
            message: String(localized: "\(title) on Joylogue: \(link.absoluteString)"),
            link: link,
            pngData: data
        )
    }

    private func cover(for url: URL?) async -> UIImage? {
        guard let url = IGDBImage.url(url, size: .coverBig2x) else { return nil }
        return try? await imagePipeline.image(for: url)
    }

    private func render(_ card: some View) -> Data? {
        let renderer = ImageRenderer(content: card
            .environment(\.colorScheme, .dark)
            .dynamicTypeSize(.large))
        renderer.scale = Self.scale
        renderer.proposedSize = ProposedViewSize(Self.size)
        return renderer.uiImage?.pngData()
    }
}
