import SwiftUI

/// Badge gallery: "3 of 10 earned", then every badge with its medallion, title and tier or
/// progress. A plain `List` (no lazy grid: AGENTS.md "No lazy grids for audited text").
struct BadgesView<ViewModel: BadgesViewModel>: View {
    @State private var viewModel: ViewModel
    let onOpen: (BadgeID) -> Void

    init(viewModel: ViewModel, onOpen: @escaping (BadgeID) -> Void) {
        self.viewModel = viewModel
        self.onOpen = onOpen
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JLColor.background)
            .navigationTitle("Badges")
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.load() }
            .task { await viewModel.observeLibrary() }
            .accessibilityIdentifier(A11yID.Badges.screen)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .accessibilityLabel(Text("Loading"))
        case .empty:
            StateView(title: "No badges available.", message: "Save, play and rate games to earn badges.", systemImage: "trophy", iconColor: JLColor.accent) {
                EmptyView()
            }
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .loaded(let badges):
            List {
                Section {
                    ForEach(badges) { badge in
                        BadgeRow(progress: badge) { onOpen(badge.id) }
                            .listRowBackground(JLColor.surface)
                    }
                } header: {
                    Text("\(viewModel.earnedCount) of \(badges.count) earned")
                        .font(JLFont.callout.weight(.semibold))
                        .foregroundStyle(JLColor.textPrimary)
                        .textCase(nil)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
    }
}

/// One badge: medallion, title, and the tier ("Gold ★★★") or progress ("Locked · 2 of 5").
private struct BadgeRow: View {
    let progress: BadgeProgress
    let onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: JLSpacing.medium) {
                BadgeMedallion(
                    systemImage: progress.definition.systemImage,
                    isUnlocked: progress.isUnlocked,
                    diameter: dynamicTypeSize.isAccessibilitySize ? 36 : 48
                )
                VStack(alignment: .leading, spacing: JLSpacing.xxSmall) {
                    Text(progress.definition.title)
                        .font(JLFont.body.weight(.semibold))
                        .foregroundStyle(JLColor.textPrimary)
                    Group {
                        BadgeStateLabel(progress: progress)
                        if let next = progress.nextMilestone {
                            Text("\(min(progress.current, next.target)) of \(next.target)")
                        }
                    }
                    .font(JLFont.caption)
                    .jlSecondaryText()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(JLFont.caption)
                    .foregroundStyle(JLColor.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, JLSpacing.xxSmall)
            .frame(minHeight: JLLayout.minTouchTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Shows the badge's tiers and progress"))
        .accessibilityIdentifier(A11yID.Badges.row(progress.id))
    }
}

#Preview("Filled") {
    NavigationStack { BadgesView(viewModel: BadgesViewModelPreview.demo, onOpen: { _ in }) }
}

#Preview("Nothing earned, light") {
    NavigationStack { BadgesView(viewModel: BadgesViewModelPreview.fresh, onOpen: { _ in }) }
        .preferredColorScheme(.light)
}

#Preview("Empty") {
    NavigationStack { BadgesView(viewModel: BadgesViewModelPreview(state: .empty), onOpen: { _ in }) }
}

#Preview("Error") {
    NavigationStack { BadgesView(viewModel: BadgesViewModelPreview(state: .failed(.server)), onOpen: { _ in }) }
}

#Preview("AX5") {
    NavigationStack { BadgesView(viewModel: BadgesViewModelPreview.demo, onOpen: { _ in }) }
        .dynamicTypeSize(.accessibility5)
}
