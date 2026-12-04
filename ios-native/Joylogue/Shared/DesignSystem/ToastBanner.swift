import SwiftUI

/// The current toast from `ToastCenter` (icon + message). Tap to dismiss.
struct ToastBanner: View {
    let toast: ToastCenter.Toast
    let onDismiss: () -> Void

    var body: some View {
        Button(action: onDismiss) {
            Label {
                Text(toast.message)
                    .multilineTextAlignment(.leading)
            } icon: {
                Image(systemName: toast.systemImage)
                    .foregroundStyle(toast.style == .success ? JLColor.success : JLColor.danger)
            }
            .font(JLFont.callout)
            .foregroundStyle(JLColor.textPrimary)
            .padding(.horizontal, JLSpacing.medium)
            .padding(.vertical, JLSpacing.xSmall)
            .frame(minHeight: JLLayout.minTouchTarget)
            .background(JLColor.surfaceElevated, in: .capsule)
            .overlay(Capsule().strokeBorder(JLColor.hairline, lineWidth: 1))
            .shadow(color: JLColor.coverScrim.opacity(0.3), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Dismisses the message"))
        .accessibilityIdentifier(A11yID.Root.toast)
    }
}
