import SwiftUI

/// Minimal onboarding gate (M1): welcome copy, "Where do you play?" with five platform toggles,
/// Continue, and "Skip for now". The full flow (cover wall, first game, "Played it already?")
/// arrives in M2.
struct OnboardingView<ViewModel: OnboardingViewModel>: View {
    @State private var viewModel: ViewModel
    let onFinished: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(viewModel: ViewModel, onFinished: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onFinished = onFinished
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: JLSpacing.large) {
                VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                    Text(verbatim: "JOYLOGUE")
                        .font(JLFont.caption.weight(.bold))
                        .foregroundStyle(JLColor.accent)
                    Text("Never lose your next game.")
                        .font(JLFont.hero)
                        .foregroundStyle(JLColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                }
                VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
                    Text("Where do you play?")
                        .jlRailHeading()
                        .foregroundStyle(JLColor.textPrimary)
                    Text("Pick every platform you use. We will keep discovery relevant to your setup.")
                        .font(JLFont.body)
                        .jlSecondaryText()
                }
                platforms
                actions
            }
            .padding(JLSpacing.large)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .background(JLColor.background)
        .sensoryFeedback(.selection, trigger: viewModel.selectedPlatforms)
        .accessibilityIdentifier(A11yID.Onboarding.screen)
    }

    /// A non-lazy `Grid`: five fixed tiles, two per row (one at accessibility sizes).
    private var platforms: some View {
        let perRow = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        let rows = stride(from: 0, to: PlatformPreference.allCases.count, by: perRow).map {
            Array(PlatformPreference.allCases[$0..<min($0 + perRow, PlatformPreference.allCases.count)])
        }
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

    private var actions: some View {
        VStack(spacing: JLSpacing.xSmall) {
            Button {
                viewModel.finish()
                onFinished()
            } label: {
                Text("Continue").frame(maxWidth: .infinity)
            }
            .buttonStyle(.jlPrimary)
            .disabled(!viewModel.canContinue)
            .accessibilityIdentifier(A11yID.Onboarding.continue)

            Button("Skip for now") {
                viewModel.skip()
                onFinished()
            }
            .buttonStyle(.jlSecondary)
            .accessibilityHint(Text("Skip platform selection"))
            .accessibilityIdentifier(A11yID.Onboarding.skip)
        }
    }
}

/// A platform toggle: icon, name and a checkmark when selected (never color alone).
private struct PlatformToggleTile: View {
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
            .padding(JLSpacing.medium)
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

// Onboarding reads and writes only local preferences, so it has no loading or error state;
// the "empty" preview is the initial state with nothing selected.
#Preview("Filled") {
    OnboardingView(viewModel: OnboardingViewModelPreview(selectedPlatforms: [.playstation, .pc]), onFinished: {})
}

#Preview("Empty, light") {
    OnboardingView(viewModel: OnboardingViewModelPreview(), onFinished: {})
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    OnboardingView(viewModel: OnboardingViewModelPreview(selectedPlatforms: [.nintendo]), onFinished: {})
        .dynamicTypeSize(.accessibility5)
}
