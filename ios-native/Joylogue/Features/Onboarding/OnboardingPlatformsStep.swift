import SwiftUI

/// "Where do you play?": five platform toggles, then Continue (needs at least one).
struct OnboardingPlatformsStep<ViewModel: OnboardingViewModel>: View {
    let viewModel: ViewModel

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: JLSpacing.large) {
            VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                Text("Where do you play?")
                    .font(JLFont.hero)
                    .foregroundStyle(JLColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Pick every platform you use. We will keep discovery relevant to your setup.")
                    .font(JLFont.body)
                    .jlSecondaryText()
            }
            platforms
            Button(action: viewModel.continueFromPlatforms) {
                Text("Continue").frame(maxWidth: .infinity)
            }
            .buttonStyle(.jlPrimary)
            .disabled(!viewModel.canContinue)
            .accessibilityIdentifier(A11yID.Onboarding.continue)
        }
    }

    /// A non-lazy `Grid`: five fixed tiles, two per row (one at accessibility sizes).
    private var platforms: some View {
        let perRow = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        let all = PlatformPreference.allCases
        let rows = stride(from: 0, to: all.count, by: perRow).map { Array(all[$0..<min($0 + perRow, all.count)]) }
        return Grid(horizontalSpacing: JLSpacing.medium, verticalSpacing: JLSpacing.medium) {
            ForEach(rows, id: \.self) { row in
                GridRow {
                    ForEach(row) { platform in
                        PlatformToggleTile(platform: platform, isSelected: viewModel.selectedPlatforms.contains(platform)) {
                            viewModel.toggle(platform)
                        }
                    }
                    if row.count < perRow { Color.clear.gridCellUnsizedAxes([.horizontal, .vertical]) }
                }
            }
        }
    }
}

/// A platform toggle: icon, name and a checkmark when selected (never color alone).
struct PlatformToggleTile: View {
    let platform: PlatformPreference
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: JLSpacing.xSmall) {
                Image(systemName: platform.systemImage)
                    .accessibilityHidden(true)
                Text(platform.label)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .fontWeight(.semibold)
                    .foregroundStyle(isSelected ? JLColor.accent : JLColor.textPrimary)
                    .accessibilityHidden(true)
            }
            .font(JLFont.callout)
            .foregroundStyle(JLColor.textPrimary)
            // 12 pt sides: "PlayStation" fits a two-column tile without hyphenating (German).
            .padding(.horizontal, JLSpacing.xSmall + JLSpacing.xxSmall)
            .padding(.vertical, JLSpacing.medium)
            .frame(maxWidth: .infinity, minHeight: JLLayout.minTouchTarget, maxHeight: .infinity)
            .background(JLColor.surface, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
            .overlay {
                // Selection: an accent border plus the checkmark (never color alone).
                if isSelected {
                    RoundedRectangle(cornerRadius: JLRadius.medium, style: .continuous)
                        .strokeBorder(JLColor.accent, lineWidth: 2)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(A11yID.Onboarding.platform(platform))
    }
}
