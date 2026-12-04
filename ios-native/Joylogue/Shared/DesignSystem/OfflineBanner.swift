import SwiftUI

/// "You're offline" capsule shown while `NetworkMonitor` reports no connection. Announced to
/// VoiceOver when it appears. Opaque (not glass) so its text keeps its contrast.
struct OfflineBanner: View {
    var body: some View {
        Label {
            Text("You're offline")
        } icon: {
            Image(systemName: "wifi.slash")
        }
        .font(JLFont.callout)
        .foregroundStyle(JLColor.textPrimary)
        .padding(.horizontal, JLSpacing.medium)
        .padding(.vertical, JLSpacing.xSmall)
        .frame(minHeight: JLLayout.minTouchTarget)
        .background(JLColor.surfaceElevated, in: .capsule)
        .overlay(Capsule().strokeBorder(JLColor.warning, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(A11yID.Root.offlineBanner)
        .onAppear {
            AccessibilityNotification.Announcement(String(localized: "You're offline")).post()
        }
    }
}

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

#Preview("Banners") {
    VStack(spacing: JLSpacing.medium) {
        OfflineBanner()
        ToastBanner(toast: .init(message: "Added to backlog", style: .success), onDismiss: {})
        ToastBanner(toast: .init(message: "Unable to add game", style: .failure), onDismiss: {})
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(JLColor.background)
}
