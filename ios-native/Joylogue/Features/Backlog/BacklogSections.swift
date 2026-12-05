import SwiftUI

/// Playing Now: a view-aligned carousel of full-width cards that shrink and fade while they
/// scroll off center (off with Reduce Motion), or a vertical list at accessibility sizes.
/// Empty: a dashed placeholder card.
struct PlayingNowCarousel: View {
    let entries: [BacklogEntry]
    let namespace: Namespace.ID?
    let onOpen: (Game) -> Void
    let onUpdateProgress: (Int) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if entries.isEmpty {
            emptyCard
        } else if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: JLSpacing.medium) {
                ForEach(entries) { card($0) }
            }
            .padding(.horizontal, JLSpacing.medium)
        } else {
            let isStatic = reduceMotion
            ScrollView(.horizontal) {
                LazyHStack(spacing: JLSpacing.medium) {
                    ForEach(entries) { entry in
                        card(entry)
                            // Full width, so no card is ever half off screen (its text would clip).
                            .containerRelativeFrame(.horizontal)
                            .scrollTransition(.interactive) { content, phase in
                                content
                                    .scaleEffect(isStatic || phase.isIdentity ? 1 : 0.97)
                                    .opacity(isStatic || phase.isIdentity ? 1 : 0.72)
                            }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, JLSpacing.medium, for: .scrollContent)
            .scrollIndicators(.hidden)
            .accessibilityIdentifier(A11yID.Backlog.playingNow)
        }
    }

    private func card(_ entry: BacklogEntry) -> some View {
        PlayingNowCard(entry: entry, namespace: namespace, onOpen: { onOpen(entry.game) }, onUpdateProgress: { onUpdateProgress(entry.gameID) })
    }

    private var emptyCard: some View {
        VStack(spacing: JLSpacing.xSmall) {
            Image(systemName: "play.circle")
                .font(JLFont.title)
                .foregroundStyle(JLColor.textSecondary)
                .accessibilityHidden(true)
            Text("Nothing in progress")
                .font(JLFont.callout)
                .foregroundStyle(JLColor.textPrimary)
            Text("Mark a game as Playing to keep it close.")
                .font(JLFont.caption)
                .jlSecondaryText()
                .multilineTextAlignment(.center)
        }
        .padding(JLSpacing.large)
        .frame(maxWidth: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: JLRadius.large, style: .continuous)
                .strokeBorder(JLColor.controlBorder, style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
        }
        .padding(.horizontal, JLSpacing.medium)
        .accessibilityElement(children: .combine)
    }
}

/// One Playing Now card: cover, title, genres, progress, and a play button for the progress sheet.
struct PlayingNowCard: View {
    let entry: BacklogEntry
    let namespace: Namespace.ID?
    let onOpen: () -> Void
    let onUpdateProgress: () -> Void

    @ScaledMetric(relativeTo: .body) private var coverWidth: CGFloat = 78
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout = isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: JLSpacing.medium))
            : AnyLayout(HStackLayout(alignment: .center, spacing: JLSpacing.medium))
        let content = isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: JLSpacing.xSmall))
            : AnyLayout(HStackLayout(spacing: JLSpacing.medium))
        layout {
            Button(action: onOpen) {
                content {
                    cover
                    VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                        Text(entry.game.name)
                            .font(JLFont.body.weight(.semibold))
                            .foregroundStyle(JLColor.textPrimary)
                            .multilineTextAlignment(.leading)
                        Group {
                            if entry.game.genres.isEmpty {
                                Text("Currently playing")
                            } else {
                                Text(verbatim: entry.game.genres.prefix(2).joined(separator: " · "))
                            }
                        }
                        .font(JLFont.caption)
                        .jlSecondaryText()
                        ProgressView(value: Double(min(entry.progressPercent, 100)), total: 100)
                            .tint(JLColor.accent)
                        Text("\(entry.progressPercent) percent")
                            .font(JLFont.caption)
                            .jlSecondaryText()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Open \(entry.game.name)"))
            .accessibilityValue(Text("\(entry.progressPercent) percent"))
            .accessibilityIdentifier(A11yID.Backlog.playingCard(entry.gameID))

            Button(action: onUpdateProgress) {
                Image(systemName: "play.fill")
                    .font(JLFont.body)
                    // The circle is a fixed 44 pt: the glyph stops growing before it overflows
                    // (AX5); the Large Content Viewer shows it big.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(JLColor.primaryButtonForeground)
                    .frame(width: JLLayout.minTouchTarget, height: JLLayout.minTouchTarget)
                    .background(JLColor.primaryButtonBackground, in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityShowsLargeContentViewer()
            .accessibilityLabel(Text("Update progress for \(entry.game.name)"))
            .accessibilityIdentifier(A11yID.Backlog.playingProgress(entry.gameID))
        }
        .padding(JLSpacing.medium)
        .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.large, style: .continuous))
    }

    @ViewBuilder
    private var cover: some View {
        let view = GameCoverView(title: entry.game.name, url: entry.game.coverURL, size: .coverBig, cornerRadius: JLRadius.small)
            .frame(width: dynamicTypeSize.isAccessibilitySize ? coverWidth * 0.6 : coverWidth)
        if let namespace {
            view.matchedTransitionSource(id: entry.gameID, in: namespace)
        } else {
            view
        }
    }
}

/// The library as a row of covers on a ledge, plus "All games, 12 games".
struct AllGamesCard: View {
    let entries: [BacklogEntry]
    let namespace: Namespace.ID?
    let onOpenGame: (Game) -> Void
    let onOpenAll: () -> Void

    @ScaledMetric(relativeTo: .body) private var coverWidth: CGFloat = 84
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !dynamicTypeSize.isAccessibilitySize {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .bottom, spacing: JLSpacing.medium) {
                        ForEach(entries) { entry in
                            Button { onOpenGame(entry.game) } label: {
                                cover(entry)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(entry.game.name))
                        }
                    }
                    .padding(.horizontal, JLSpacing.medium)
                    .padding(.top, JLSpacing.medium)
                    .padding(.bottom, JLSpacing.xSmall)
                }
                .scrollIndicators(.hidden)
                Rectangle()
                    .fill(JLColor.surfaceElevated)
                    .frame(height: JLSpacing.xSmall)
                    .accessibilityHidden(true)
            }
            Button(action: onOpenAll) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("All games")
                            .font(JLFont.body.weight(.semibold))
                            .foregroundStyle(JLColor.textPrimary)
                        Text("\(entries.count) games")
                            .font(JLFont.caption)
                            .jlSecondaryText()
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(JLFont.callout.weight(.semibold))
                        .foregroundStyle(JLColor.textSecondary)
                        .accessibilityHidden(true)
                }
                .padding(JLSpacing.medium)
                .frame(minHeight: JLLayout.minTouchTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(A11yID.Backlog.allGames)
        }
        .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.large, style: .continuous))
        .clipShape(.rect(cornerRadius: JLRadius.large, style: .continuous))
        .padding(.horizontal, JLSpacing.medium)
    }

    @ViewBuilder
    private func cover(_ entry: BacklogEntry) -> some View {
        let view = GameCoverView(title: entry.game.name, url: entry.game.coverURL, size: .coverBig, cornerRadius: JLRadius.small)
            .frame(width: coverWidth)
        if let namespace {
            view.matchedTransitionSource(id: entry.gameID, in: namespace)
        } else {
            view
        }
    }
}

/// 2×2 cards (one column at accessibility sizes): icon, label, count and the latest cover.
struct StatusCardGrid: View {
    let summaries: [BacklogScreen.StatusSummary]
    let onOpen: (BacklogStatus) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // A non-lazy `Grid`: four fixed cards.
        let perRow = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        let rows = stride(from: 0, to: summaries.count, by: perRow).map { Array(summaries[$0..<min($0 + perRow, summaries.count)]) }
        Grid(horizontalSpacing: JLSpacing.medium, verticalSpacing: JLSpacing.medium) {
            ForEach(rows, id: \.first?.id) { row in
                GridRow {
                    ForEach(row) { summary in
                        Button { onOpen(summary.status) } label: {
                            StatusCard(summary: summary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("\(Text(summary.status.label)), \(Text("\(summary.count) games"))"))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier(A11yID.Backlog.statusCard(summary.status))
                    }
                }
            }
        }
        .padding(.horizontal, JLSpacing.medium)
    }
}

private struct StatusCard: View {
    let summary: BacklogScreen.StatusSummary
    @ScaledMetric(relativeTo: .body) private var coverWidth: CGFloat = 44

    /// The icon and the latest cover share the top row, so the status name gets the card's full
    /// width (German "Abgeschlossen" hyphenated next to the cover).
    var body: some View {
        VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            HStack(alignment: .top, spacing: JLSpacing.xSmall) {
                Image(systemName: summary.status.systemImage)
                    .font(JLFont.railHeading)
                    .foregroundStyle(JLColor.accent)
                    // Decorative (the card's label names the status); "checkmark.circle.fill"
                    // would otherwise bring the system's "Selected" label and trait.
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                if let latest = summary.latest {
                    GameCoverView(title: latest.name, url: latest.coverURL, size: .coverSmall, cornerRadius: JLRadius.small)
                        .frame(width: coverWidth)
                }
            }
            Text(summary.status.label)
                .font(JLFont.callout)
                .foregroundStyle(JLColor.textPrimary)
            Text("\(summary.count) games")
                .font(JLFont.caption)
                .jlSecondaryText()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(JLSpacing.medium)
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.large, style: .continuous))
        .contentShape(.rect)
    }
}
