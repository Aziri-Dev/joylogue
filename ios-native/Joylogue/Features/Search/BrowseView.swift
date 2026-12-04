import SwiftUI

/// Browse, shown on the Search tab while the query is shorter than two characters
/// (`app/(tabs)/(search)/index.tsx`): six platform cards with "View all platforms", then the 23
/// genres as pills. At accessibility sizes the cards and pills stack one per row.
struct BrowseView: View {
    let onOpen: (BrowseTarget) -> Void
    let onOpenPlatformList: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// A plain `List` with one row per line of cards or pills. Not a `ScrollView`: under the
    /// search drawer a scroll view's accessibility frames stay offset by the drawer's height (taps
    /// and audits miss). Not one big row: the list caches row heights, so a whole grid in one row
    /// can't grow with Dynamic Type. Small rows self-size.
    var body: some View {
        List {
            row {
                SectionHeader(title: "Platforms", seeAllLabel: "View all platforms", identifier: A11yID.Browse.allPlatforms, action: onOpenPlatformList)
                    .padding(.horizontal, -JLSpacing.medium)
            }
            ForEach(chunks(BrowseCatalog.featured), id: \.first?.id) { platforms in
                row {
                    HStack(alignment: .top, spacing: JLSpacing.medium) {
                        ForEach(platforms) { platformCard($0) }
                        if platforms.count < perRow { Color.clear.frame(maxWidth: .infinity) }
                    }
                }
            }
            ForEach(Array(chunks(BrowseCatalog.genres).enumerated()), id: \.offset) { index, genres in
                row {
                    VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                        // The heading shares the first pill row: a text-only list row becomes a
                        // cell-sized element that failed the Dynamic Type audit.
                        if index == 0 {
                            Text("Genres")
                                .jlRailHeading()
                                .foregroundStyle(JLColor.textPrimary)
                                .padding(.top, JLSpacing.medium)
                        }
                        HStack(alignment: .top, spacing: JLSpacing.xSmall) {
                            ForEach(genres) { genrePill($0) }
                            if genres.count < perRow { Color.clear.frame(maxWidth: .infinity) }
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .accessibilityIdentifier(A11yID.Browse.screen)
    }

    /// Two per row; one at accessibility sizes.
    private var perRow: Int { dynamicTypeSize.isAccessibilitySize ? 1 : 2 }

    private func chunks<Item>(_ items: [Item]) -> [[Item]] {
        stride(from: 0, to: items.count, by: perRow).map { Array(items[$0..<min($0 + perRow, items.count)]) }
    }

    private func row(@ViewBuilder _ content: () -> some View) -> some View {
        content()
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: JLSpacing.xxSmall, leading: JLSpacing.medium, bottom: JLSpacing.xxSmall, trailing: JLSpacing.medium))
    }

    private func platformCard(_ platform: BrowsePlatform) -> some View {
        Button { onOpen(.platform(platform)) } label: {
            HStack(spacing: JLSpacing.xSmall) {
                Image(systemName: platform.systemImage)
                    .foregroundStyle(JLColor.accent)
                    .accessibilityHidden(true)
                Text(platform.label)
                    .foregroundStyle(JLColor.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .font(JLFont.callout)
            .padding(JLSpacing.medium)
            .frame(maxWidth: .infinity, minHeight: JLLayout.minTouchTarget)
            .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Browse \(String(localized: platform.label)) games"))
        .accessibilityIdentifier(A11yID.Browse.platform(platform.slug))
    }

    private func genrePill(_ genre: BrowseGenre) -> some View {
        Button { onOpen(.genre(genre)) } label: {
            Text(genre.label)
                .font(JLFont.callout)
                .foregroundStyle(JLColor.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, JLSpacing.medium)
                .padding(.vertical, JLSpacing.xSmall)
                .frame(maxWidth: .infinity, minHeight: JLLayout.minTouchTarget)
                .background(JLColor.surface, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(A11yID.Browse.genre(genre.id))
    }
}

#Preview("Browse") {
    NavigationStack { BrowseView(onOpen: { _ in }, onOpenPlatformList: {}).background(JLColor.background) }
}

#Preview("Browse, light") {
    NavigationStack { BrowseView(onOpen: { _ in }, onOpenPlatformList: {}).background(JLColor.background) }
        .preferredColorScheme(.light)
}

#Preview("Browse, AX5") {
    NavigationStack { BrowseView(onOpen: { _ in }, onOpenPlatformList: {}).background(JLColor.background) }
        .dynamicTypeSize(.accessibility5)
}
