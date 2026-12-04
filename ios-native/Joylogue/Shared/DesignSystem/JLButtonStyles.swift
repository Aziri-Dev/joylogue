import SwiftUI

/// Primary action: an opaque pill using the primary-button tokens (#121212 on white in dark,
/// white on #141414 in light: 18.7:1 / 18.4:1, plan §3.1). Opaque rather than `.glassProminent`
/// because a translucent label background can't guarantee text contrast over arbitrary content;
/// Liquid Glass stays on toolbars and the tab bar. Disabled buttons switch to `textSecondary` on
/// `surfaceElevated` (≥ 6:1) instead of fading, so their label stays readable.
struct JLPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(JLFont.callout)
            .multilineTextAlignment(.center)
            .foregroundStyle(isEnabled ? JLColor.primaryButtonForeground : JLColor.textSecondary)
            .padding(.horizontal, JLSpacing.large)
            .padding(.vertical, JLSpacing.xSmall)
            .frame(minWidth: JLLayout.minTouchTarget, minHeight: JLLayout.minTouchTarget)
            .background(isEnabled ? JLColor.primaryButtonBackground : JLColor.surfaceElevated, in: .capsule)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(.capsule)
    }
}

extension ButtonStyle where Self == JLPrimaryButtonStyle {
    static var jlPrimary: JLPrimaryButtonStyle { JLPrimaryButtonStyle() }
}

/// Secondary text action ("Skip for now", "Update", "Read more"): accent text with a hit area of
/// at least 44×44 pt, no background.
struct JLSecondaryButtonStyle: ButtonStyle {
    var role: ButtonRole?
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(JLFont.callout)
            .multilineTextAlignment(.center)
            .foregroundStyle(configuration.role == .destructive ? JLColor.danger : JLColor.accent)
            .padding(.horizontal, JLSpacing.xSmall)
            .frame(minWidth: JLLayout.minTouchTarget, minHeight: JLLayout.minTouchTarget)
            .contentShape(.rect)
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.5)
    }
}

extension ButtonStyle where Self == JLSecondaryButtonStyle {
    static var jlSecondary: JLSecondaryButtonStyle { JLSecondaryButtonStyle() }
}
