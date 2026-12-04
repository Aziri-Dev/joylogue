import SwiftUI

/// One game in a rail: the game and the line under its title ("Dec 8 · PC", "4.5 h · Indie").
struct HomeRailItem: Identifiable, Equatable {
    let game: Game
    let caption: Text

    var id: Int { game.id }

    static func == (lhs: HomeRailItem, rhs: HomeRailItem) -> Bool { lhs.game == rhs.game }
}

/// A Home rail (plan §3.4 `HomeRail`): a heading (with "see all" when there is a feed), then a
/// skeleton while loading, the games once loaded, and nothing at all when empty or failed.
///
/// Normally a horizontal, view-aligned row of covers sized so whole cards fit the width (a card
/// is never half off screen, so its title never clips); at accessibility sizes a vertical list.
struct HomeRail: View {
    let id: String
    let title: LocalizedStringResource
    var subtitle: LocalizedStringResource?
    /// VoiceOver label of the heading when it opens a feed ("See all Coming Soon").
    var seeAllLabel: LocalizedStringResource?
    var onSeeAll: (() -> Void)?
    let state: LoadState<[HomeRailItem]>
    let namespace: Namespace.ID?
    let onOpen: (Game) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        switch state {
        case .loading:
            section { skeleton }
        case .loaded(let items):
            section { content(items) }
        case .empty, .failed:
            EmptyView()
        }
    }

    private func section(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            header
            content()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.Home.rail(id))
    }

    @ViewBuilder
    private var header: some View {
        if let onSeeAll, let seeAllLabel {
            SectionHeader(title: title, subtitle: subtitle, seeAllLabel: seeAllLabel, identifier: A11yID.Home.railSeeAll(id), action: onSeeAll)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .jlRailHeading()
                    .foregroundStyle(JLColor.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(JLFont.caption)
                        .jlSecondaryText()
                }
            }
            .padding(.horizontal, JLSpacing.medium)
        }
    }

    /// Whole cards per screen width.
    private var columns: Int { horizontalSizeClass == .regular ? 5 : 3 }

    @ViewBuilder
    private func content(_ items: [HomeRailItem]) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: JLSpacing.xSmall) {
                ForEach(items) { item in
                    HomeRailRow(item: item, railID: id, namespace: namespace) { onOpen(item.game) }
                }
            }
            .padding(.horizontal, JLSpacing.medium)
        } else {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: JLSpacing.medium) {
                    ForEach(items) { item in
                        HomeRailCard(item: item, railID: id, namespace: namespace) { onOpen(item.game) }
                            .containerRelativeFrame(.horizontal, count: columns, spacing: JLSpacing.medium)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, JLSpacing.medium, for: .scrollContent)
            .scrollIndicators(.hidden)
        }
    }

    private var skeleton: some View {
        HStack(alignment: .top, spacing: JLSpacing.medium) {
            ForEach(0..<columns, id: \.self) { _ in
                VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                    RoundedRectangle(cornerRadius: JLRadius.coverMin, style: .continuous)
                        .fill(JLColor.surfaceElevated)
                        .aspectRatio(3 / 4, contentMode: .fit)
                    Text(verbatim: "Loading title")
                        .font(JLFont.callout)
                    Text(verbatim: "Caption")
                        .font(JLFont.caption)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, JLSpacing.medium)
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}

/// A cover with its title and caption; one VoiceOver element that opens the game.
private struct HomeRailCard: View {
    let item: HomeRailItem
    let railID: String
    let namespace: Namespace.ID?
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                cover
                Text(item.game.name)
                    .font(JLFont.callout.weight(.semibold))
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(.leading)
                item.caption
                    .font(JLFont.caption)
                    .jlSecondaryText()
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens game details"))
        .accessibilityIdentifier(A11yID.Home.railItem(railID, item.game.id))
    }

    @ViewBuilder
    private var cover: some View {
        let view = GameCoverView(title: item.game.name, url: item.game.coverURL, size: .coverBig, cornerRadius: JLRadius.coverMin)
        if let namespace {
            view.matchedTransitionSource(id: item.game.id, in: namespace)
        } else {
            view
        }
    }
}

/// The accessibility-size form of a rail card: a small cover beside the text.
private struct HomeRailRow: View {
    let item: HomeRailItem
    let railID: String
    let namespace: Namespace.ID?
    let onOpen: () -> Void

    @ScaledMetric(relativeTo: .body) private var coverWidth: CGFloat = 32

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                cover
                Text(item.game.name)
                    .font(JLFont.body.weight(.semibold))
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(.leading)
                item.caption
                    .font(JLFont.caption)
                    .jlSecondaryText()
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(JLSpacing.medium)
            .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens game details"))
        .accessibilityIdentifier(A11yID.Home.railItem(railID, item.game.id))
    }

    @ViewBuilder
    private var cover: some View {
        let view = GameCoverView(title: item.game.name, url: item.game.coverURL, size: .coverSmall, cornerRadius: JLRadius.small)
            .frame(width: min(coverWidth, 96))
        if let namespace {
            view.matchedTransitionSource(id: item.game.id, in: namespace)
        } else {
            view
        }
    }
}
