import SwiftUI

/// Shared layout for empty and error states: icon, title, message and an optional action,
/// centred and scrollable so nothing clips at accessibility sizes.
struct StateView<Actions: View>: View {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let systemImage: String
    let iconColor: Color
    @ViewBuilder let actions: Actions

    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 44

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: JLSpacing.medium) {
                    Image(systemName: systemImage)
                        .font(.system(size: iconSize, weight: .regular))
                        .foregroundStyle(iconColor)
                        .accessibilityHidden(true)
                    VStack(spacing: JLSpacing.xSmall) {
                        Text(title)
                            .font(JLFont.title)
                            .foregroundStyle(JLColor.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(message)
                            .font(JLFont.body)
                            .jlSecondaryText()
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    actions
                        .padding(.top, JLSpacing.xSmall)
                }
                .padding(.horizontal, JLSpacing.large)
                .padding(.vertical, JLSpacing.xLarge)
                .frame(maxWidth: JLLayout.maxContentWidth)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
