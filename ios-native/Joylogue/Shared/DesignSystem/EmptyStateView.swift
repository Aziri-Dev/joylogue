import SwiftUI

/// Empty state with an optional primary action (plan §3.4).
struct EmptyStateView: View {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let systemImage: String
    var action: Action?

    struct Action {
        let title: LocalizedStringResource
        let identifier: String
        let perform: () -> Void
    }

    var body: some View {
        StateView(title: title, message: message, systemImage: systemImage, iconColor: JLColor.accent) {
            if let action {
                Button(action: action.perform) {
                    Text(action.title)
                }
                .buttonStyle(.jlPrimary)
                .accessibilityIdentifier(action.identifier)
            }
        }
    }
}

#Preview("With action") {
    EmptyStateView(
        title: "No games here yet",
        message: "Save your first game to start your library.",
        systemImage: "sparkles",
        action: .init(title: "Search games", identifier: "preview", perform: {})
    )
    .background(JLColor.background)
    .preferredColorScheme(.dark)
}

#Preview("Light") {
    EmptyStateView(
        title: "No games here yet",
        message: "Save your first game to start your library.",
        systemImage: "sparkles",
        action: .init(title: "Search games", identifier: "preview", perform: {})
    )
    .background(JLColor.background)
    .preferredColorScheme(.light)
}

#Preview("AX5") {
    EmptyStateView(
        title: "No games here yet",
        message: "Save your first game to start your library.",
        systemImage: "sparkles",
        action: .init(title: "Search games", identifier: "preview", perform: {})
    )
    .background(JLColor.background)
    .dynamicTypeSize(.accessibility5)
}
