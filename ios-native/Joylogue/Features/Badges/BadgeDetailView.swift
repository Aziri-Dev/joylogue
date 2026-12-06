import SwiftUI

/// One badge: the medallion in its tier's metal (with a glow of the same material), title, description, progress toward the next tier and every tier
/// with its goal and the date it was earned.
struct BadgeDetailView<ViewModel: BadgeDetailViewModel>: View {
    @State private var viewModel: ViewModel

    init(viewModel: ViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JLColor.background)
            .navigationTitle(Text(viewModel.state.value?.definition.title ?? "Badges"))
            .navigationBarTitleDisplayMode(.inline)
            .task { await viewModel.load() }
            .accessibilityIdentifier(A11yID.Badges.detail)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .accessibilityLabel(Text("Loading"))
        case .empty:
            ErrorStateView(error: .notFound)
        case .failed(let error):
            ErrorStateView(error: error) {
                Task { await viewModel.load() }
            }
        case .loaded(let progress):
            loaded(progress)
        }
    }

    private func loaded(_ progress: BadgeProgress) -> some View {
        ScrollView {
            VStack(spacing: JLSpacing.large) {
                VStack(spacing: JLSpacing.medium) {
                    BadgeMedallion(systemImage: progress.definition.systemImage, tier: progress.highestTier, size: 168)
                        .background { BadgeGlow(tier: progress.highestTier) }
                    VStack(spacing: JLSpacing.xSmall) {
                        Text(progress.definition.title)
                            .font(JLFont.hero)
                            .foregroundStyle(JLColor.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        BadgeStateLabel(progress: progress)
                            .font(JLFont.callout)
                            .foregroundStyle(JLColor.textPrimary)
                            .accessibilityElement(children: .combine)
                        Text(progress.definition.description)
                            .font(JLFont.body)
                            .jlSecondaryText()
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                }

                if let next = progress.nextMilestone {
                    VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                        Text("\(min(progress.current, next.target)) of \(next.target)")
                            .font(JLFont.callout)
                            .foregroundStyle(JLColor.textPrimary)
                        ProgressView(value: progress.fraction)
                            .tint(JLColor.accent)
                            .accessibilityHidden(true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier(A11yID.Badges.progress)
                }

                VStack(spacing: 0) {
                    ForEach(Array(progress.milestones.enumerated()), id: \.offset) { index, milestone in
                        MilestoneRow(milestone: milestone)
                        if index < progress.milestones.count - 1 {
                            Divider().overlay(JLColor.hairline)
                        }
                    }
                }
                .padding(.horizontal, JLSpacing.medium)
                .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
            }
            .padding(JLSpacing.medium)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
    }
}

/// "Bronze · Goal: 5" with a checkmark and the date once earned, or a lock.
private struct MilestoneRow: View {
    let milestone: BadgeProgress.Milestone

    var body: some View {
        HStack(spacing: JLSpacing.medium) {
            Image(systemName: milestone.isUnlocked ? "checkmark.circle.fill" : "lock")
                .foregroundStyle(milestone.isUnlocked ? JLColor.success : JLColor.textSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Text(milestone.tier.label)) · Goal: \(milestone.target)")
                    .font(JLFont.callout)
                    .foregroundStyle(JLColor.textPrimary)
                if let date = milestone.unlockedAt {
                    Text("Earned \(date.formatted(date: .abbreviated, time: .omitted))")
                        .font(JLFont.caption)
                        .jlSecondaryText()
                } else {
                    Text("Locked")
                        .font(JLFont.caption)
                        .jlSecondaryText()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, JLSpacing.xSmall)
        .frame(minHeight: JLLayout.minTouchTarget)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Earned (gold path)") {
    NavigationStack { BadgeDetailView(viewModel: BadgeDetailViewModelPreview.demo(.rollCredits)) }
}

#Preview("Locked, light") {
    NavigationStack { BadgeDetailView(viewModel: BadgeDetailViewModelPreview.demo(.spreadTheWord)) }
        .preferredColorScheme(.light)
}

#Preview("Empty") {
    NavigationStack { BadgeDetailView(viewModel: BadgeDetailViewModelPreview(state: .empty)) }
}

#Preview("Error") {
    NavigationStack { BadgeDetailView(viewModel: BadgeDetailViewModelPreview(state: .failed(.server))) }
}

#Preview("AX5") {
    NavigationStack { BadgeDetailView(viewModel: BadgeDetailViewModelPreview.demo(.critic)) }
        .dynamicTypeSize(.accessibility5)
}
