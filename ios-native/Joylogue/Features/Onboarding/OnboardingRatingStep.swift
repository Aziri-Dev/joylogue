import SwiftUI

/// "Played it already?" (`onboarding-rating-screen.tsx`): the picked game and an optional
/// half-star rating. Continue saves it as Completed with the rating, or as Want to play without
/// one, and finishes onboarding.
struct OnboardingRatingStep<ViewModel: OnboardingViewModel>: View {
    @Bindable var viewModel: ViewModel
    let onFinished: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: JLSpacing.large) {
            if let game = viewModel.selectedGame {
                VStack(spacing: JLSpacing.medium) {
                    GameCoverView(title: game.name, url: game.coverURL, cornerRadius: JLRadius.coverMax)
                        .containerRelativeFrame(.horizontal) { width, _ in
                            // Expo: 168–210 pt wide; smaller at accessibility sizes.
                            dynamicTypeSize.isAccessibilitySize ? min(width * 0.35, 140) : min(max(width * 0.45, 168), 210)
                        }
                    Text(game.name)
                        .font(JLFont.title)
                        .foregroundStyle(JLColor.textPrimary)
                        .multilineTextAlignment(.center)
                }
            }
            VStack(spacing: JLSpacing.xSmall) {
                Text("Played it already?")
                    .font(JLFont.hero)
                    .foregroundStyle(JLColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Give it a rating, or leave it empty to start in Want to play.")
                    .font(JLFont.body)
                    .jlSecondaryText()
            }
            .multilineTextAlignment(.center)
            HalfStarRatingControl(rating: $viewModel.rating, isEnabled: !viewModel.isSaving)
            Button {
                Task { if await viewModel.finish() { onFinished() } }
            } label: {
                Group {
                    if viewModel.isSaving {
                        ProgressView()
                    } else {
                        Text("Continue")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.jlPrimary)
            .disabled(viewModel.isSaving)
            .accessibilityHint(Text("Adds this game and completes onboarding"))
            .accessibilityIdentifier(A11yID.Onboarding.finish)
        }
        .frame(maxWidth: .infinity)
    }
}
