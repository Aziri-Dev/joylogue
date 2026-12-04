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

extension View {
    /// Shows `OfflineBanner` at the top of this screen's content, below its navigation bar and
    /// search field, while `isOffline` is true.
    func jlOfflineBanner(_ isOffline: Bool) -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            if isOffline {
                OfflineBanner()
                    .padding(.vertical, JLSpacing.xxSmall)
                    .frame(maxWidth: .infinity)
                    .transition(.opacity)
            }
        }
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
