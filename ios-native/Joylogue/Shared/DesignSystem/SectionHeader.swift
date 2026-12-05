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
            VStack(alignment: .leading, spacing: 2) {
                // The chevron sits on the title's baseline (iOS 26 section-header style), not
                // centered on the title and subtitle together.
                HStack(alignment: .firstTextBaseline, spacing: JLSpacing.xSmall) {
                    Text(title)
                        .font(JLFont.railHeading)
                        .foregroundStyle(JLColor.textPrimary)
                    Image(systemName: "chevron.right")
                        .font(JLFont.callout.weight(.semibold))
                        .foregroundStyle(JLColor.textSecondary)
                        .accessibilityHidden(true)
                }
                if let subtitle {
                    Text(subtitle)
                        .font(JLFont.caption)
                        .jlSecondaryText()
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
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
