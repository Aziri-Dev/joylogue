import SwiftUI

/// One search result: cover, title, year and platforms, plus either the tracked status or "Add".
/// The row and the Add button are separate accessibility elements; at accessibility sizes the
/// layout stacks vertically so nothing is cut off.
struct SearchResultRow: View {
    let game: Game
    let status: BacklogStatus?
    let isAdding: Bool
    let namespace: Namespace.ID?
    let onOpen: () -> Void
    let onAdd: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var coverWidth: CGFloat = 52

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: JLSpacing.xSmall))
            : AnyLayout(HStackLayout(spacing: JLSpacing.medium))
        layout {
            Button(action: onOpen) {
                HStack(spacing: JLSpacing.medium) {
                    cover
                    VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                        Text(game.name)
                            .font(JLFont.body.weight(.semibold))
                            .foregroundStyle(JLColor.textPrimary)
                            .multilineTextAlignment(.leading)
                        metadata
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("Opens game details"))
            .accessibilityIdentifier(A11yID.Search.row(game.id))

            trailing
        }
        .padding(.vertical, JLSpacing.xxSmall)
    }

    @ViewBuilder
    private var cover: some View {
        let view = GameCoverView(title: game.name, url: game.coverURL, size: .coverSmall, cornerRadius: JLRadius.small)
            .frame(width: dynamicTypeSize.isAccessibilitySize ? coverWidth * 0.6 : coverWidth)
        if let namespace {
            view.matchedTransitionSource(id: game.id, in: namespace)
        } else {
            view
        }
    }

    @ViewBuilder
    private var metadata: some View {
        let year = game.releaseDate?.formatted(Date.FormatStyle(timeZone: .gmt).year())
        let platforms = game.platforms.prefix(2).formatted()
        let extra = max(game.platforms.count - 2, 0)
        VStack(alignment: .leading, spacing: 2) {
            if let year {
                Text(verbatim: year)
            }
            if !platforms.isEmpty {
                if extra > 0 {
                    Text("\(platforms) +\(extra)")
                } else {
                    Text(verbatim: platforms)
                }
            }
        }
        .font(JLFont.caption)
        .jlSecondaryText()
    }

    @ViewBuilder
    private var trailing: some View {
        if let status {
            Label {
                Text(status.label)
            } icon: {
                Image(systemName: status.systemImage)
            }
            .labelStyle(.iconOnly)
            .font(JLFont.body)
            .foregroundStyle(JLColor.accent)
            .frame(minWidth: JLLayout.minTouchTarget, minHeight: JLLayout.minTouchTarget)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(game.name): \(Text(status.label))"))
        } else {
            Button(action: onAdd) {
                if isAdding {
                    ProgressView()
                } else {
                    Text("Add")
                }
            }
            .buttonStyle(.jlPrimary)
            .disabled(isAdding)
            .accessibilityLabel(Text("Add \(game.name)"))
            .accessibilityIdentifier(A11yID.Search.add(game.id))
        }
    }
}
