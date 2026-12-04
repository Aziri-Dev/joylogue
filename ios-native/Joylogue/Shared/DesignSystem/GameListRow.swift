import SwiftUI

/// A game in a list (feeds, browse results, onboarding search): a small cover beside the title and
/// one or two caption lines. One VoiceOver element that opens the game. At accessibility sizes the
/// cover shrinks so the title keeps its width.
struct GameListRow: View {
    let game: Game
    let caption: Text?
    let namespace: Namespace.ID?
    let identifier: String
    let onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var coverWidth: CGFloat = 52

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: JLSpacing.medium) {
                cover
                VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                    Text(game.name)
                        .font(JLFont.body.weight(.semibold))
                        .foregroundStyle(JLColor.textPrimary)
                    if let caption {
                        caption
                            .font(JLFont.caption)
                            .jlSecondaryText()
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, JLSpacing.xxSmall)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens game details"))
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private var cover: some View {
        let view = GameCoverView(title: game.name, url: game.coverURL, size: .coverSmall, cornerRadius: JLRadius.small)
            .frame(width: dynamicTypeSize.isAccessibilitySize ? min(coverWidth * 0.4, 72) : coverWidth)
        if let namespace {
            view.matchedTransitionSource(id: game.id, in: namespace)
        } else {
            view
        }
    }
}

/// Placeholder rows while a list loads.
struct GameListSkeleton: View {
    var body: some View {
        List {
            ForEach(0..<6, id: \.self) { index in
                GameListRow(game: Game(id: -index - 1, name: "Loading game title"), caption: Text(verbatim: "Platform · 2026"),
                            namespace: nil, identifier: "", onOpen: {})
                    .listRowBackground(JLColor.surface)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .redacted(reason: .placeholder)
        .disabled(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}
