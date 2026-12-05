import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// A rendered share card (plan §2.6, #29): a PNG plus the text that goes with it (which carries
/// the `joylogue-swift://` deep link). Shared with `ShareLink` as a `Transferable` image.
nonisolated struct ShareCard: Transferable, Equatable, Sendable {
    /// What the card shows; also the share sheet's title.
    let title: String
    /// "Hades is on my Joylogue backlog. joylogue-swift://game/113112"
    let message: String
    let link: URL
    let pngData: Data

    var previewImage: Image {
        UIImage(data: pngData).map { Image(uiImage: $0) } ?? Image(systemName: "photo")
    }

    /// A card without an image, for previews (the share button shows; the sheet needs a device).
    static func preview(title: String, link: URL) -> ShareCard {
        ShareCard(title: title, message: "\(title) \(link.absoluteString)", link: link, pngData: Data())
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in card.pngData }
            .suggestedFileName { "\($0.title).png" }
    }
}

/// The lists that can be shared as a list card.
nonisolated enum ShareList: Hashable, Sendable, Identifiable {
    /// Every game being played.
    case playingNow
    /// The highest-rated games.
    case topRated
    /// A status collection (Want to play, Completed, Shelved, Abandoned).
    case status(BacklogStatus)

    /// Games on a list card.
    static let maxGames = 5
    /// The lists Settings offers to share.
    static let settingsLists: [ShareList] = [.playingNow, .topRated]

    var id: String {
        switch self {
        case .playingNow: "playingNow"
        case .topRated: "topRated"
        case .status(let status): "status.\(status.rawValue)"
        }
    }

    /// The share list for a status collection.
    init(collection status: BacklogStatus) {
        self = status == .playing ? .playingNow : .status(status)
    }

    var title: LocalizedStringResource {
        switch self {
        case .playingNow: "Playing now"
        case .topRated: "Top rated"
        case .status(let status): status.label
        }
    }

    var systemImage: String {
        switch self {
        case .playingNow: BacklogStatus.playing.systemImage
        case .topRated: "star.fill"
        case .status(let status): status.systemImage
        }
    }

    var deepLink: DeepLink {
        switch self {
        case .playingNow: .backlog(status: .playing)
        case .topRated: .backlog(status: .completed)
        case .status(let status): .backlog(status: status)
        }
    }

    /// The games on the card, in card order: newest first for a status (as the backlog lists
    /// them), the best rating first for Top rated (newest first on ties).
    func games(from entries: [BacklogEntry]) -> [BacklogEntry] {
        let picked: [BacklogEntry] = switch self {
        case .playingNow: entries.filter { $0.status == .playing }
        case .status(let status): entries.filter { $0.status == status }
        case .topRated:
            entries.filter { $0.rating != nil }.sorted { left, right in
                if left.rating != right.rating { return (left.rating?.value ?? 0) > (right.rating?.value ?? 0) }
                return left.addedAt > right.addedAt
            }
        }
        return Array(picked.prefix(Self.maxGames))
    }
}
