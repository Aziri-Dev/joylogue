import SwiftUI

/// "Estimated playtime": main story, main + extras and completionist, each only when known.
/// Lengths under an hour show minutes, longer ones whole hours (at least 1), like Expo.
struct GamePlaytimeSection: View {
    let playtime: GameDetail.Playtime

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct Row: Identifiable {
        let id: String
        let label: LocalizedStringResource
        let duration: Duration
    }

    private var rows: [Row] {
        [
            playtime.mainStory.map { Row(id: "main", label: "Main story", duration: $0) },
            playtime.mainPlusExtras.map { Row(id: "extras", label: "Main + extras", duration: $0) },
            playtime.completionist.map { Row(id: "completionist", label: "Completionist", duration: $0) },
        ]
        .compactMap(\.self)
        .filter { $0.duration > .zero }
    }

    var body: some View {
        let rows = self.rows
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                Text("Estimated playtime")
                    .jlRailHeading()
                    .foregroundStyle(JLColor.textPrimary)
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        rowView(row)
                        if row.id != rows.last?.id {
                            Divider().overlay(JLColor.hairline)
                        }
                    }
                }
                .padding(.horizontal, JLSpacing.medium)
                .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11yID.GameDetail.playtime)
        }
    }

    private func rowView(_ row: Row) -> some View {
        let stacks = dynamicTypeSize.isAccessibilitySize
        let layout = stacks
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: JLSpacing.xxSmall))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: JLSpacing.medium))
        return layout {
            Text(row.label)
                .font(JLFont.callout)
                .jlSecondaryText()
            if !stacks { Spacer(minLength: JLSpacing.xSmall) }
            Text(verbatim: Self.format(row.duration))
                .font(JLFont.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(JLColor.textPrimary)
        }
        .padding(.vertical, JLSpacing.xSmall + JLSpacing.xxSmall)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// "45 min" under an hour, otherwise rounded whole hours ("39 hr"), localized by Foundation.
    static func format(_ duration: Duration) -> String {
        let seconds = Double(duration.components.seconds)
        let rounded: Duration = seconds < 3_600
            ? .seconds(max(1, (seconds / 60).rounded()) * 60)
            : .seconds(max(1, (seconds / 3_600).rounded()) * 3_600)
        return rounded.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}

/// "Links": the game's websites, official first (`GameWebsiteLink`). Each row opens the link
/// in the browser.
struct GameLinksSection: View {
    let links: [GameWebsiteLink]

    var body: some View {
        if !links.isEmpty {
            VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                Text("Links")
                    .jlRailHeading()
                    .foregroundStyle(JLColor.textPrimary)
                VStack(spacing: 0) {
                    ForEach(links) { link in
                        row(link)
                        if link.id != links.last?.id {
                            Divider().overlay(JLColor.hairline)
                        }
                    }
                }
                .padding(.horizontal, JLSpacing.medium)
                .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11yID.GameDetail.links)
        }
    }

    private func row(_ link: GameWebsiteLink) -> some View {
        Link(destination: link.url) {
            HStack(spacing: JLSpacing.medium) {
                Image(systemName: link.systemImage)
                    .font(JLFont.callout)
                    .foregroundStyle(JLColor.accent)
                    .frame(minWidth: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    label(link)
                        .font(JLFont.callout)
                        .foregroundStyle(JLColor.textPrimary)
                    Text(verbatim: link.host)
                        .font(JLFont.caption)
                        .jlSecondaryText()
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.up.right")
                    .font(JLFont.caption)
                    .foregroundStyle(JLColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, JLSpacing.xSmall + JLSpacing.xxSmall)
            .frame(minHeight: JLLayout.minTouchTarget)
            .contentShape(.rect)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens in your browser"))
        .accessibilityIdentifier(A11yID.GameDetail.link(link.host))
    }

    private func label(_ link: GameWebsiteLink) -> Text {
        switch link.label {
        case .brand(let name): Text(verbatim: name)
        case .officialWebsite: Text("Official website")
        case .communityWiki: Text("Community wiki")
        case .website: Text("Website")
        }
    }
}

/// "Screenshots": a horizontal rail of 16:9 thumbnails; tapping one opens the full-screen viewer
/// at that screenshot (zoom transition from the thumbnail).
struct GameScreenshotsSection: View {
    let screenshots: [URL]
    let onOpen: (Int) -> Void
    let namespace: Namespace.ID

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if !screenshots.isEmpty {
            VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                Text("Screenshots")
                    .jlRailHeading()
                    .foregroundStyle(JLColor.textPrimary)
                    .padding(.horizontal, JLSpacing.medium)
                ScrollView(.horizontal) {
                    HStack(spacing: JLSpacing.medium) {
                        ForEach(Array(screenshots.enumerated()), id: \.offset) { index, url in
                            thumbnail(url, index: index)
                                // 72 % of the width, 240–300 pt (Expo); wider at accessibility sizes.
                                .containerRelativeFrame(.horizontal) { width, _ in
                                    dynamicTypeSize.isAccessibilitySize ? width : min(max(width * 0.72, 240), 300)
                                }
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .contentMargins(.horizontal, JLSpacing.medium, for: .scrollContent)
                .scrollIndicators(.hidden)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(A11yID.GameDetail.screenshots)
        }
    }

    private func thumbnail(_ url: URL, index: Int) -> some View {
        Button { onOpen(index) } label: {
            Color.clear
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay {
                    CachedAsyncImage(url: IGDBImage.url(url, size: .screenshotBig)) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        ZStack {
                            JLColor.surfaceElevated
                            Image(systemName: "photo")
                                .font(JLFont.title)
                                .foregroundStyle(JLColor.textSecondary)
                        }
                    }
                }
                .clipShape(.rect(cornerRadius: JLRadius.medium, style: .continuous))
                .matchedTransitionSource(id: index, in: namespace)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Screenshot \(index + 1) of \(screenshots.count)"))
        .accessibilityHint(Text("Opens the screenshot full screen"))
        .accessibilityIdentifier(A11yID.GameDetail.screenshot(index))
    }
}

/// "Trailer": the YouTube thumbnail with a play glyph; tapping opens the video in YouTube or the
/// browser (no web views in the app).
struct GameTrailerSection: View {
    let trailerURL: URL
    let videoID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            Text("Trailer")
                .jlRailHeading()
                .foregroundStyle(JLColor.textPrimary)
            Link(destination: trailerURL) {
                Color.clear
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(url: thumbnailURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            JLColor.surfaceElevated
                        }
                    }
                    .overlay {
                        Image(systemName: "play.fill")
                            .font(JLFont.title)
                            // Stays inside its fixed 64 pt circle at accessibility sizes.
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .foregroundStyle(JLColor.primaryButtonForeground)
                            .frame(width: 64, height: 64)
                            .background(JLColor.primaryButtonBackground, in: .circle)
                    }
                    .clipShape(.rect(cornerRadius: JLRadius.medium, style: .continuous))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Watch the trailer on YouTube"))
            .accessibilityAddTraits(.isLink)
            .accessibilityIdentifier(A11yID.GameDetail.trailer)
        }
    }

    private var thumbnailURL: URL? {
        guard let videoID, !videoID.isEmpty else { return nil }
        return URL(string: "https://i.ytimg.com/vi/\(videoID)/hqdefault.jpg")
    }
}
