import SwiftUI

/// "Saved from YouTube · Open original post" (`game-source-row.tsx`).
struct GameSourceRow: View {
    let source: GameSource

    var body: some View {
        Link(destination: source.url) {
            HStack(spacing: JLSpacing.medium) {
                Image(systemName: "link")
                    .foregroundStyle(JLColor.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saved from \(source.name)")
                        .font(JLFont.callout)
                        .foregroundStyle(JLColor.textPrimary)
                    Text("Open original post")
                        .font(JLFont.caption)
                        .jlSecondaryText()
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .foregroundStyle(JLColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(JLSpacing.medium)
            .frame(minHeight: JLLayout.minTouchTarget)
            .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens the original post in its app or browser"))
        .accessibilityIdentifier(A11yID.GameDetail.sourceRow)
    }
}

/// "Progress" header with Update, and a card with the percentage and a bar. 100 % shows the
/// success color plus a checkmark and "Completed" (never color alone).
struct GameProgressSection: View {
    let entry: BacklogEntry
    let onUpdate: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Side by side normally; stacked at accessibility sizes so nothing breaks mid-word.
    private var row: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            row {
                heading
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                updateButton
            }
            Button(action: onUpdate) {
                card
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Update game progress"))
            .accessibilityValue(Text("\(entry.progressPercent) percent"))
            .accessibilityHint(Text("Opens the progress control"))
            .accessibilityIdentifier(A11yID.GameDetail.progressCard)
        }
    }

    private var isComplete: Bool { entry.progressPercent >= 100 }

    private var heading: some View {
        Text("Progress")
            .jlRailHeading()
            .foregroundStyle(JLColor.textPrimary)
    }

    private var updateButton: some View {
        Button("Update", action: onUpdate)
            .buttonStyle(.jlSecondary)
            .accessibilityHint(Text("Opens the progress control"))
            .accessibilityIdentifier(A11yID.GameDetail.updateProgress)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            row {
                percent
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                completedLabel
            }
            ProgressView(value: Double(min(entry.progressPercent, 100)), total: 100)
                .tint(isComplete ? JLColor.success : JLColor.accent)
            subtitle
                .font(JLFont.caption)
                .jlSecondaryText()
        }
        .padding(JLSpacing.medium)
        .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
        .contentShape(.rect)
    }

    private var percent: some View {
        Text(entry.progressPercent, format: .percent.scale(1))
            .font(JLFont.title)
            .monospacedDigit()
            .foregroundStyle(JLColor.textPrimary)
    }

    @ViewBuilder
    private var completedLabel: some View {
        if isComplete {
            Label {
                    Text("Completed")
                } icon: {
                    // Not "Selected" (the symbol's automatic label): the text says it.
                    Image(systemName: "checkmark.circle.fill").accessibilityHidden(true)
                }
                .font(JLFont.callout)
                .foregroundStyle(JLColor.success)
        }
    }

    @ViewBuilder
    private var subtitle: some View {
        if let completedAt = entry.completedAt, entry.status == .completed {
            Text("Completed on \(completedAt.formatted(date: .abbreviated, time: .omitted))")
        } else if let startedAt = entry.startedAt {
            Text("Playing since \(startedAt.formatted(date: .abbreviated, time: .omitted))")
        } else {
            Text("Not started yet")
        }
    }
}

/// Release date, developers, publishers, platforms, genres and game modes.
struct GameDetailsSection: View {
    let detail: GameDetail

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let rows = self.rows
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                Text("Details")
                    .jlRailHeading()
                    .foregroundStyle(JLColor.textPrimary)
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        DetailRow(row: row, stacks: dynamicTypeSize.isAccessibilitySize)
                        if row.id != rows.last?.id {
                            Divider().overlay(JLColor.hairline)
                        }
                    }
                }
                .padding(.horizontal, JLSpacing.medium)
                .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
            }
        }
    }

    struct Row: Identifiable {
        let id: String
        let label: LocalizedStringResource
        let systemImage: String
        let value: String
    }

    private var rows: [Row] {
        var rows: [Row] = []
        let game = detail.game
        if let date = game.releaseDate {
            rows.append(Row(id: "release", label: "Release date", systemImage: "calendar",
                            value: date.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: .gmt))))
        }
        if !detail.developers.isEmpty {
            rows.append(Row(id: "developers", label: detail.developers.count > 1 ? "Developers" : "Developer",
                            systemImage: "hammer", value: detail.developers.formatted()))
        }
        if !detail.publishers.isEmpty {
            rows.append(Row(id: "publishers", label: detail.publishers.count > 1 ? "Publishers" : "Publisher",
                            systemImage: "building.2", value: detail.publishers.formatted()))
        }
        if !game.platforms.isEmpty {
            rows.append(Row(id: "platforms", label: "Platforms", systemImage: "gamecontroller", value: game.platforms.formatted()))
        }
        if !game.genres.isEmpty {
            rows.append(Row(id: "genres", label: "Genres", systemImage: "tag", value: game.genres.formatted()))
        }
        if !game.gameModes.isEmpty {
            rows.append(Row(id: "modes", label: "Game modes", systemImage: "person.2", value: game.gameModes.formatted()))
        }
        return rows
    }

    private struct DetailRow: View {
        let row: Row
        let stacks: Bool

        var body: some View {
            let layout = stacks
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: JLSpacing.xxSmall))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: JLSpacing.medium))
            layout {
                Label {
                    Text(row.label)
                } icon: {
                    Image(systemName: row.systemImage)
                }
                .font(JLFont.callout)
                .jlSecondaryText()
                if !stacks { Spacer(minLength: JLSpacing.xSmall) }
                Text(verbatim: row.value)
                    .font(JLFont.callout)
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(stacks ? .leading : .trailing)
            }
            .padding(.vertical, JLSpacing.xSmall + JLSpacing.xxSmall)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

/// The summary with "Read more" / "Read less". Collapsed, it shows a complete excerpt cut at a
/// word boundary instead of a line-limited text: truncated text fails the Dynamic Type audit,
/// and an excerpt never clips at any size.
struct GameDescriptionSection: View {
    let summary: String
    @State private var isExpanded = false

    static let excerptLength = 240

    var body: some View {
        let excerpt = Self.excerpt(summary)
        VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            Text("Description")
                .jlRailHeading()
                .foregroundStyle(JLColor.textPrimary)
            Text(verbatim: isExpanded || excerpt == nil ? summary : excerpt ?? summary)
                .font(JLFont.body)
                .foregroundStyle(JLColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if excerpt != nil {
                Button(isExpanded ? "Read less" : "Read more") {
                    isExpanded.toggle()
                }
                .buttonStyle(.jlSecondary)
                .accessibilityIdentifier(A11yID.GameDetail.readMore)
            }
        }
    }

    /// The first `excerptLength` characters cut at the last space, plus "…"; `nil` when the
    /// summary is short enough to show whole.
    static func excerpt(_ text: String) -> String? {
        guard text.count > excerptLength + 40 else { return nil }
        let prefix = text.prefix(excerptLength)
        let cut = prefix.lastIndex(of: " ").map { prefix[..<$0] } ?? prefix
        return cut.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) + "…"
    }
}

/// Placeholder sections while the detail loads.
struct GameDetailSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: JLSpacing.medium) {
            Text(verbatim: "Details placeholder")
                .font(JLFont.railHeading)
            Text(verbatim: String(repeating: "Loading the game description. ", count: 6))
                .font(JLFont.body)
        }
        .padding(.horizontal, JLSpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}
