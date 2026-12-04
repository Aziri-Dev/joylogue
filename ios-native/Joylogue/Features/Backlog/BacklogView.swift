import SwiftUI

/// Backlog tab. M0: empty state only; the shelves and status cards arrive in M1.
struct BacklogView: View {
    var onSearch: () -> Void = {}

    var body: some View {
        EmptyStateView(
            title: "Your backlog is empty",
            message: "Search by title, then add it directly to your backlog.",
            systemImage: "books.vertical",
            action: .init(title: "Search games", identifier: A11yID.Backlog.searchButton, perform: onSearch)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.Backlog.emptyState)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JLColor.background)
        .navigationTitle("Backlog")
    }
}

#Preview("Empty") {
    NavigationStack { BacklogView() }
        .preferredColorScheme(.dark)
}

#Preview("Empty, light") {
    NavigationStack { BacklogView() }
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    NavigationStack { BacklogView() }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
