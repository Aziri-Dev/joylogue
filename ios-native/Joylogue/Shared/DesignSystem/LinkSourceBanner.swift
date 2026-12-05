import SwiftUI

/// "Adding from YouTube": shown on Search after link import fell back to it, so the user knows
/// the next game they add keeps the link. The close button stops keeping it.
struct LinkSourceBanner: View {
    let source: GameSource
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: JLSpacing.xSmall) {
            HStack(spacing: JLSpacing.xSmall) {
                Image(systemName: "link")
                    .foregroundStyle(JLColor.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Adding from \(source.name)")
                        .font(JLFont.callout)
                        .foregroundStyle(JLColor.textPrimary)
                    Text("The game you add keeps this link.")
                        .font(JLFont.caption)
                        .jlSecondaryText()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)

            Button(action: onClear) {
                Image(systemName: "xmark")
                    .font(JLFont.callout)
                    .foregroundStyle(JLColor.textSecondary)
                    .frame(width: JLLayout.minTouchTarget, height: JLLayout.minTouchTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Don't keep the link"))
            .accessibilityIdentifier(A11yID.Search.clearSource)
        }
        .padding(.leading, JLSpacing.medium)
        .padding(.vertical, JLSpacing.xxSmall)
        .background(JLColor.surfaceElevated, in: .rect(cornerRadius: JLRadius.medium, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.Search.sourceBanner)
    }
}

#Preview("Source banner") {
    LinkSourceBanner(source: GameSource(kind: .youtube, name: "YouTube", url: URL(string: "https://youtu.be/x")!), onClear: {})
        .padding()
        .frame(maxHeight: .infinity)
        .background(JLColor.background)
}
