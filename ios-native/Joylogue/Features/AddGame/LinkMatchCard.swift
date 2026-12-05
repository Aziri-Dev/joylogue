import SwiftUI

/// The resolved game (`LinkResolutionResult` in Expo): cover, "From YouTube", title, year and
/// platforms, then "Add to backlog" (or "In backlog") and "View details".
struct LinkMatchCard: View {
    let game: Game
    let source: GameSource?
    let isSaved: Bool
    let isSaving: Bool
    let onAdd: () -> Void
    let onOpenDetails: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title) private var coverWidth: CGFloat = 150

    var body: some View {
        VStack(spacing: JLSpacing.medium) {
            GameCoverView(title: game.name, url: game.coverURL, size: .coverBig2x, cornerRadius: JLRadius.coverMax)
                .frame(width: dynamicTypeSize.isAccessibilitySize ? 120 : min(coverWidth, 220))
            VStack(spacing: JLSpacing.xSmall) {
                if let source {
                    LinkSourceLabel(source: source)
                }
                Text(game.name)
                    .font(JLFont.title)
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(A11yID.AddGame.matchTitle)
                if let details {
                    Text(verbatim: details)
                        .font(JLFont.callout)
                        .jlSecondaryText()
                        .multilineTextAlignment(.center)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: JLSpacing.xxSmall) {
                Button(action: onAdd) {
                    Group {
                        if isSaving {
                            ProgressView()
                        } else if isSaved {
                            Label("In backlog", systemImage: "checkmark")
                        } else {
                            Label("Add to backlog", systemImage: "plus")
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.jlPrimary)
                .disabled(isSaved || isSaving)
                .accessibilityLabel(isSaved ? Text("\(game.name) is in your backlog") : Text("Add \(game.name)"))
                .accessibilityIdentifier(A11yID.AddGame.add)

                Button(action: onOpenDetails) {
                    Label("View details", systemImage: "info.circle")
                }
                .buttonStyle(.jlSecondary)
                .accessibilityLabel(Text("View \(game.name) details"))
                .accessibilityHint(Text("Opens the full game details"))
                .accessibilityIdentifier(A11yID.AddGame.details)
            }
            .frame(maxWidth: 340)
        }
        .padding(JLSpacing.large)
        .frame(maxWidth: .infinity)
        .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.large, style: .continuous))
    }

    private var details: String? {
        let parts = [
            game.releaseDate?.formatted(Date.FormatStyle(timeZone: .gmt).year()),
            game.platforms.prefix(3).formatted(.list(type: .and, width: .narrow)),
        ]
        .compactMap { $0 }
        .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// "From YouTube" with a link icon (never color alone).
struct LinkSourceLabel: View {
    let source: GameSource

    var body: some View {
        Label {
            Text("From \(source.name)")
        } icon: {
            Image(systemName: "link")
        }
        .font(JLFont.callout)
        .foregroundStyle(JLColor.textSecondary)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Match card") {
    ScrollView {
        LinkMatchCard(
            game: PreviewFixtures.hades,
            source: SourceClassifier.source(for: AddGameViewModelPreview.youTubeURL),
            isSaved: false,
            isSaving: false,
            onAdd: {},
            onOpenDetails: {}
        )
        .padding()
    }
    .background(JLColor.background)
    .environment(\.imagePipeline, .disabled)
}
