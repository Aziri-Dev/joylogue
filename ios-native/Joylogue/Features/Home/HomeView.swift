import SwiftUI

/// Home tab. M0: empty state only; Tonight's Pick and the rails arrive in M2.
struct HomeView: View {
    var onSearch: () -> Void = {}

    var body: some View {
        EmptyStateView(
            title: "No games here yet",
            message: "Save your first game to start your library.",
            systemImage: "sparkles",
            action: .init(title: "Search games", identifier: A11yID.Home.searchButton, perform: onSearch)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.Home.emptyState)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JLColor.background)
        .navigationTitle("Home")
    }
}

#Preview("Empty") {
    NavigationStack { HomeView() }
        .preferredColorScheme(.dark)
}

#Preview("Empty, light") {
    NavigationStack { HomeView() }
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    NavigationStack { HomeView() }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
