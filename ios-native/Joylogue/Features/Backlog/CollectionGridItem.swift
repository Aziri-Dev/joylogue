import SwiftUI

/// A cover in the collection grid: title, status (in "All games") and stars. Long-press for the
/// status menu; in Edit mode a delete badge removes it.
struct CollectionGridItem: View {
    let entry: BacklogEntry
    let showsStatus: Bool
    let isEditing: Bool
    let namespace: Namespace.ID?
    let onOpen: () -> Void
    let onRemove: () -> Void
    let onSetStatus: @MainActor (BacklogStatus) -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                cover
                Text(entry.game.name)
                    .font(JLFont.caption.weight(.semibold))
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(.leading)
                if showsStatus {
                    StatusPill(status: entry.status)
                }
                if let rating = entry.rating {
                    StarRatingView(rating: rating, spacing: 1)
                        .font(JLFont.captionSmall)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isEditing)
        .contextMenu {
            CollectionItemMenu(entry: entry, onSetStatus: onSetStatus, onRemove: onRemove)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: Text("Remove from backlog"), onRemove)
        .accessibilityIdentifier(A11yID.Collection.item(entry.gameID))
        .overlay(alignment: .topLeading) {
            if isEditing {
                Button(action: onRemove) {
                    Image(systemName: "minus.circle.fill")
                        .font(JLFont.railHeading)
                        // Stays inside its 44 pt hit area at accessibility sizes.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(JLColor.primaryButtonForeground, JLColor.danger)
                        .frame(width: JLLayout.minTouchTarget, height: JLLayout.minTouchTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .offset(x: -JLSpacing.xSmall, y: -JLSpacing.xSmall)
                .accessibilityLabel(Text("Remove \(entry.game.name)"))
                .accessibilityIdentifier(A11yID.Collection.delete(entry.gameID))
            }
        }
    }

    @ViewBuilder
    private var cover: some View {
        let view = GameCoverView(title: entry.game.name, url: entry.game.coverURL)
        if let namespace {
            view.matchedTransitionSource(id: entry.gameID, in: namespace)
        } else {
            view
        }
    }
}

/// A shelf row: the cover as a game case (a darker spine on the left), title, status, stars and
/// where it was saved from.
struct ShelfRow: View {
    let entry: BacklogEntry
    let showsStatus: Bool
    let namespace: Namespace.ID?
    let onOpen: () -> Void

    @ScaledMetric(relativeTo: .body) private var coverWidth: CGFloat = 64
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: JLSpacing.medium) {
                gameCase
                VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                    Text(entry.game.name)
                        .font(JLFont.body.weight(.semibold))
                        .foregroundStyle(JLColor.textPrimary)
                        .multilineTextAlignment(.leading)
                    if showsStatus {
                        StatusPill(status: entry.status)
                    }
                    if let rating = entry.rating {
                        StarRatingView(rating: rating, spacing: 1)
                            .font(JLFont.caption)
                    }
                    Text(entry.sourceKind.label)
                        .font(JLFont.caption)
                        .jlSecondaryText()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(A11yID.Collection.item(entry.gameID))
    }

    @ViewBuilder
    private var gameCase: some View {
        let cover = GameCoverView(title: entry.game.name, url: entry.game.coverURL, size: .coverBig, cornerRadius: JLRadius.small)
            .frame(width: dynamicTypeSize.isAccessibilitySize ? coverWidth * 0.6 : coverWidth)
            .overlay(alignment: .leading) {
                // The case's spine.
                UnevenRoundedRectangle(topLeadingRadius: JLRadius.small, bottomLeadingRadius: JLRadius.small, style: .continuous)
                    .fill(JLColor.coverScrim.opacity(0.6))
                    .frame(width: JLSpacing.xSmall)
                    .accessibilityHidden(true)
            }
        if let namespace {
            cover.matchedTransitionSource(id: entry.gameID, in: namespace)
        } else {
            cover
        }
    }
}
