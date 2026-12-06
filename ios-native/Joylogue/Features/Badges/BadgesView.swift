import SwiftUI

/// Badge gallery (`app/(badges)/badges.tsx`): three columns of medallions with the title and
/// "Unlocked" or "2 / 5", plus a toolbar menu to filter (all / earned / not yet earned) and sort
/// (badge path / closest to earning / title). A non-lazy `Grid` (AGENTS.md "No lazy grids for
/// audited text"); one column at accessibility sizes.
struct BadgesView<ViewModel: BadgesViewModel>: View {
    @State private var viewModel: ViewModel
    let onOpen: (BadgeID) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
            .toolbar { toolbar }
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
            StateView(title: "No badges yet", message: "Save, play and rate games to earn badges.", systemImage: "trophy", iconColor: JLColor.accent) {
                EmptyView()
            }
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .loaded:
            let badges = viewModel.visibleBadges
            if badges.isEmpty {
                StateView(title: "No badges available.", message: "Save, play and rate games to earn badges.", systemImage: "trophy", iconColor: JLColor.accent) {
                    Button("All badges") { viewModel.filter = .all }
                        .buttonStyle(.jlSecondary)
                }
            } else {
                grid(badges)
            }
        }
    }

    private func grid(_ badges: [BadgeProgress]) -> some View {
        let perRow = dynamicTypeSize.isAccessibilitySize ? 1 : 3
        let rows = stride(from: 0, to: badges.count, by: perRow).map { Array(badges[$0..<min($0 + perRow, badges.count)]) }
        return ScrollView {
            Grid(horizontalSpacing: 12, verticalSpacing: JLSpacing.medium) {
                ForEach(rows, id: \.first?.id) { row in
                    GridRow(alignment: .top) {
                        ForEach(row) { badge in
                            BadgeTile(progress: badge) { onOpen(badge.id) }
                        }
                        // Keep the columns when the last row isn't full.
                        ForEach(0..<(perRow - row.count), id: \.self) { _ in
                            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                        }
                    }
                }
            }
            .padding(.horizontal, JLSpacing.large)
            .padding(.vertical, JLSpacing.medium)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker(selection: $viewModel.filter) {
                    ForEach(BadgeGalleryFilter.allCases) { Text($0.label).tag($0) }
                } label: {
                    Label("Status", systemImage: "trophy")
                }
                .pickerStyle(.menu)
                Picker(selection: $viewModel.sort) {
                    ForEach(BadgeGallerySort.allCases) { Text($0.label).tag($0) }
                } label: {
                    Label("Sort by", systemImage: "arrow.up.arrow.down")
                }
                .pickerStyle(.menu)
            } label: {
                Label(
                    "Badge filters",
                    systemImage: viewModel.isFiltering
                        ? "line.3.horizontal.decrease.circle.fill"
                        : "line.3.horizontal.decrease.circle"
                )
            }
            .accessibilityValue(viewModel.isFiltering ? Text("Filters active") : Text("No filters"))
        }
    }
}

/// One badge: the medallion in its tier's metal (dark when locked), the title (dimmed while
/// locked) and "Unlocked" once every tier is earned, otherwise "current / next goal".
private struct BadgeTile: View {
    let progress: BadgeProgress
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(spacing: JLSpacing.xxSmall) {
                BadgeMedallion(systemImage: progress.definition.systemImage, tier: progress.highestTier, size: 88)
                    .padding(.bottom, JLSpacing.xxSmall)
                Text(progress.definition.title)
                    .font(JLFont.body.weight(.bold))
                    .foregroundStyle(progress.isUnlocked ? JLColor.textPrimary : JLColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Group {
                    if let next = progress.nextMilestone {
                        Text(verbatim: "\(min(progress.current, next.target)) / \(next.target)")
                            .monospacedDigit()
                    } else {
                        Text("Unlocked")
                    }
                }
                .font(JLFont.callout)
                .jlSecondaryText()
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, JLSpacing.xSmall)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(progress.definition.title))
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(Text("Shows the badge's tiers and progress"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(A11yID.Badges.row(progress.id))
    }

    /// "Gold" / "Locked", then "2 of 5" toward the next tier.
    private var accessibilityValue: Text {
        let state = progress.highestTier.map { Text($0.label) } ?? Text("Locked")
        guard let next = progress.nextMilestone else { return state }
        return Text("\(state), \(Text("\(min(progress.current, next.target)) of \(next.target)"))")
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
