import SwiftUI

/// Primary action: an opaque pill using the primary-button tokens (#121212 on white in dark,
/// white on #141414 in light: 18.7:1 / 18.4:1, plan §3.1). Opaque rather than `.glassProminent`
/// because a translucent label background can't guarantee text contrast over arbitrary content;
/// Liquid Glass stays on toolbars and the tab bar.
struct JLPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(JLFont.callout)
            .multilineTextAlignment(.center)
            .foregroundStyle(JLColor.primaryButtonForeground)
            .padding(.horizontal, JLSpacing.large)
            .padding(.vertical, JLSpacing.xSmall)
            .frame(minWidth: JLLayout.minTouchTarget, minHeight: JLLayout.minTouchTarget)
            .background(JLColor.primaryButtonBackground, in: .capsule)
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.5)
            .contentShape(.capsule)
    }
}

extension ButtonStyle where Self == JLPrimaryButtonStyle {
    static var jlPrimary: JLPrimaryButtonStyle { JLPrimaryButtonStyle() }
}
