import SwiftUI

/// Error state for a `UserFacingError`, with Retry when it makes sense (plan §3.4).
struct ErrorStateView: View {
    let error: UserFacingError
    var retry: (() -> Void)?

    var body: some View {
        StateView(
            title: error.title,
            message: error.message,
            systemImage: error.systemImage,
            iconColor: JLColor.warning
        ) {
            if let retry, error.isRetryable {
                Button(action: retry) {
                    Text("Retry")
                }
                .buttonStyle(.jlPrimary)
                .accessibilityIdentifier(A11yID.StateView.retry)
            }
        }
    }
}

#Preview("Offline") {
    ErrorStateView(error: .offline, retry: {})
        .background(JLColor.background)
        .preferredColorScheme(.dark)
}

#Preview("Not found, light") {
    ErrorStateView(error: .notFound)
        .background(JLColor.background)
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    ErrorStateView(error: .rateLimited, retry: {})
        .background(JLColor.background)
        .dynamicTypeSize(.accessibility5)
}
