import SwiftUI

/// The onboarding flow (`app/(onboarding)/*`): a cover wall welcome, then platforms, first game
/// and "Played it already?" with a progress bar, Back, and Skip on every step.
struct OnboardingView<ViewModel: OnboardingViewModel>: View {
    @State private var viewModel: ViewModel
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(viewModel: ViewModel, onFinished: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onFinished = onFinished
    }

    var body: some View {
        Group {
            switch viewModel.step {
            case .welcome:
                OnboardingWelcomeStep(onStart: viewModel.start, onSkip: skip)
            case .platforms, .firstGame, .rating:
                stepScreen
            }
        }
        .background(JLColor.background)
        .animation(JLMotion.standard(reduceMotion: reduceMotion), value: viewModel.step)
        .sensoryFeedback(.selection, trigger: viewModel.selectedPlatforms)
        .hapticFeedback(viewModel.haptic)
        .accessibilityIdentifier(A11yID.Onboarding.screen)
    }

    private func skip() {
        viewModel.skip()
        onFinished()
    }

    private var stepScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: JLSpacing.large) {
                OnboardingStepHeader(step: viewModel.step, onBack: viewModel.back, onSkip: skip)
                switch viewModel.step {
                case .welcome:
                    EmptyView()
                case .platforms:
                    OnboardingPlatformsStep(viewModel: viewModel)
                case .firstGame:
                    OnboardingFirstGameStep(viewModel: viewModel)
                case .rating:
                    OnboardingRatingStep(viewModel: viewModel, onFinished: onFinished)
                }
            }
            .padding(JLSpacing.large)
            .frame(maxWidth: JLLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
            .id(viewModel.step)
            .transition(reduceMotion ? .opacity : .push(from: .trailing))
        }
        .scrollDismissesKeyboard(.immediately)
        .accessibilityIdentifier(A11yID.Onboarding.step(viewModel.step))
    }
}

/// Back, "Skip for now" and the step progress ("Onboarding step 2 of 3").
private struct OnboardingStepHeader: View {
    let step: OnboardingStep
    let onBack: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: JLSpacing.xSmall) {
            HStack {
                Button(action: onBack) {
                    Label("Back", systemImage: "chevron.left")
                }
                .buttonStyle(.jlSecondary)
                .accessibilityLabel(Text("Go back"))
                .accessibilityIdentifier(A11yID.Onboarding.back)
                Spacer(minLength: JLSpacing.xSmall)
                Button("Skip for now", action: onSkip)
                    .buttonStyle(.jlSecondary)
                    .accessibilityHint(Text("Finishes setup; you can change everything later in Settings"))
                    .accessibilityIdentifier(A11yID.Onboarding.skip)
            }
            // The bar is decorative (a 4 pt progress indicator fails the hit-area audit); the
            // caption below carries the step for everyone.
            ProgressView(value: Double(step.progressIndex), total: Double(OnboardingStep.progressCount))
                .tint(JLColor.accent)
                .accessibilityHidden(true)
            Text("Onboarding step \(step.progressIndex) of \(OnboardingStep.progressCount)")
                .font(JLFont.caption)
                .jlSecondaryText()
                .accessibilityIdentifier(A11yID.Onboarding.progress)
        }
    }
}

#Preview("Welcome") {
    OnboardingView(viewModel: OnboardingViewModelPreview(), onFinished: {})
        .environment(\.imagePipeline, .disabled)
}

#Preview("Platforms, light") {
    OnboardingView(viewModel: OnboardingViewModelPreview(step: .platforms, selectedPlatforms: [.playstation, .pc]), onFinished: {})
        .preferredColorScheme(.light)
}

#Preview("First game") {
    OnboardingView(viewModel: OnboardingViewModelPreview(step: .firstGame), onFinished: {})
        .environment(\.imagePipeline, .disabled)
}

#Preview("Search empty") {
    OnboardingView(viewModel: OnboardingViewModelPreview(step: .firstGame, results: .empty), onFinished: {})
}

#Preview("Search error") {
    OnboardingView(viewModel: OnboardingViewModelPreview(step: .firstGame, results: .failed(.offline)), onFinished: {})
}

#Preview("Rating, AX5") {
    OnboardingView(viewModel: OnboardingViewModelPreview(step: .rating, selectedGame: PreviewFixtures.hades), onFinished: {})
        .environment(\.imagePipeline, .disabled)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Welcome, AX5") {
    OnboardingView(viewModel: OnboardingViewModelPreview(), onFinished: {})
        .environment(\.imagePipeline, .disabled)
        .dynamicTypeSize(.accessibility5)
}
