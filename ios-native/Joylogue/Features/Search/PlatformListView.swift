import SwiftUI

/// Every platform (`app/platforms.tsx`) in sections, with an in-screen search. Static data, so
/// no view model: it only filters `BrowseCatalog`.
struct PlatformListView: View {
    let onOpen: (BrowseTarget) -> Void

    @State private var query = ""

    var body: some View {
        let sections = BrowseCatalog.sections(matching: query)
        Group {
            if sections.isEmpty {
                StateView(title: "No platforms found", message: "Try searching with a different title.", systemImage: "magnifyingglass", iconColor: JLColor.accent) {
                    EmptyView()
                }
            } else {
                List {
                    ForEach(sections) { section in
                        Section {
                            ForEach(section.platforms) { platform in
                                row(platform)
                            }
                        } header: {
                            Text(section.title)
                                .font(JLFont.callout.weight(.semibold))
                                .foregroundStyle(JLColor.textPrimary)
                                .textCase(nil)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JLColor.background)
        .navigationTitle("Platforms")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search platforms"))
        .accessibilityIdentifier(A11yID.Browse.platformList)
    }

    private func row(_ platform: BrowsePlatform) -> some View {
        Button { onOpen(.platform(platform)) } label: {
            HStack(spacing: JLSpacing.medium) {
                Image(systemName: platform.systemImage)
                    .foregroundStyle(JLColor.accent)
                    .frame(minWidth: 24)
                    .accessibilityHidden(true)
                Text(platform.label)
                    .foregroundStyle(JLColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(JLFont.caption.weight(.semibold))
                    .foregroundStyle(JLColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .font(JLFont.callout)
            .frame(minHeight: JLLayout.minTouchTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .listRowBackground(JLColor.surface)
        .accessibilityLabel(Text("Browse \(String(localized: platform.label)) games"))
        .accessibilityIdentifier(A11yID.Browse.platform(platform.slug))
    }
}

#Preview("Platforms") {
    NavigationStack { PlatformListView(onOpen: { _ in }) }
}

#Preview("Platforms, light") {
    NavigationStack { PlatformListView(onOpen: { _ in }) }
        .preferredColorScheme(.light)
}

#Preview("Platforms, AX5") {
    NavigationStack { PlatformListView(onOpen: { _ in }) }
        .dynamicTypeSize(.accessibility5)
}
