import SwiftUI

/// A section heading with a "see all" chevron; reads "{title}, see all" as one control.
struct SectionHeader: View {
    let title: LocalizedStringResource
    var subtitle: LocalizedStringResource?
    let seeAllLabel: LocalizedStringResource
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: JLSpacing.xSmall) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(JLFont.railHeading)
                        .foregroundStyle(JLColor.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(JLFont.caption)
                            .jlSecondaryText()
                    }
                }
                .multilineTextAlignment(.leading)
                Image(systemName: "chevron.right")
                    .font(JLFont.callout.weight(.semibold))
                    .foregroundStyle(JLColor.textSecondary)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
            }
            .frame(minHeight: JLLayout.minTouchTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, JLSpacing.medium)
        .accessibilityLabel(Text(seeAllLabel))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(identifier)
    }
}
