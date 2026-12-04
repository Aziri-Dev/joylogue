import SwiftUI

/// Search tab (`Tab(role: .search)`). M0: the field and an empty state; results arrive in M1.
/// The query lives in `AppRouter` so other screens (and M3 link import) can prefill it.
struct SearchView: View {
    @Binding var query: String

    var body: some View {
        EmptyStateView(
            title: "Search games",
            message: "Search for the game by title",
            systemImage: "magnifyingglass"
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(A11yID.Search.emptyState)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(JLColor.background)
        .navigationTitle("Search")
        // `.always`: the default drawer collapses on non-scrolling content and clips the prompt.
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search games"))
    }
}

#Preview("Empty") {
    NavigationStack { SearchView(query: .constant("")) }
        .preferredColorScheme(.dark)
}

#Preview("Empty, light") {
    NavigationStack { SearchView(query: .constant("")) }
        .preferredColorScheme(.light)
}

#Preview("AX5") {
    NavigationStack { SearchView(query: .constant("")) }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
