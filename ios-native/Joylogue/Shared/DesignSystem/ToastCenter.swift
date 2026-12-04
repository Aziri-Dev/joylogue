import Observation
import SwiftUI

/// App-wide toasts ("Added to backlog", errors). Each toast is announced to VoiceOver and
/// dismissed automatically. Shown by `ToastBanner` at the root.
@MainActor
@Observable
final class ToastCenter {
    struct Toast: Identifiable, Equatable {
        enum Style: Equatable {
            case success, failure
        }

        let id = UUID()
        let message: LocalizedStringResource
        let style: Style

        var systemImage: String {
            switch style {
            case .success: "checkmark.circle.fill"
            case .failure: "exclamationmark.triangle.fill"
            }
        }

        static func == (lhs: Toast, rhs: Toast) -> Bool { lhs.id == rhs.id }
    }

    private(set) var current: Toast?
    @ObservationIgnored private var dismissTask: Task<Void, Never>?
    @ObservationIgnored private let duration: Duration

    init(duration: Duration = .seconds(3)) {
        self.duration = duration
    }

    func show(_ message: LocalizedStringResource, style: Toast.Style = .success) {
        let toast = Toast(message: message, style: style)
        current = toast
        // Never ask for a review in a session that showed an error (plan §2.6).
        if style == .failure { RatingManager.shared.recordError() }
        AccessibilityNotification.Announcement(String(localized: message)).post()
        dismissTask?.cancel()
        dismissTask = Task { [weak self, duration] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.dismiss(toast.id)
        }
    }

    func dismiss(_ id: Toast.ID? = nil) {
        guard id == nil || current?.id == id else { return }
        current = nil
    }
}
