import SwiftUI

extension EnvironmentValues {
    /// Height of the bars above a hero scroll view (status bar + navigation bar), so a hero
    /// backdrop can reach the top of the screen. Set by `jlHeroScrollEdge()`.
    @Entry var heroTopExtension: CGFloat = 0
}

/// For a scroll view that starts with a hero backdrop (detail, Tonight's Pick), like Expo's
/// transparent header: while the content rests at the top, the backdrop runs behind the
/// navigation bar and the iOS 26 scroll-edge effect is hidden (otherwise it dims the backdrop into
/// a band behind the bar). Once the content scrolls, the edge effect comes back.
private struct HeroScrollEdgeModifier: ViewModifier {
    private struct Edge: Equatable {
        var topInset: CGFloat
        var isAtTop: Bool
    }

    @State private var edge = Edge(topInset: 0, isAtTop: true)

    func body(content: Content) -> some View {
        content
            .environment(\.heroTopExtension, edge.topInset)
            .onScrollGeometryChange(for: Edge.self) { geometry in
                Edge(
                    topInset: geometry.contentInsets.top,
                    isAtTop: geometry.contentOffset.y + geometry.contentInsets.top <= 2
                )
            } action: { _, newValue in
                edge = newValue
            }
            .scrollEdgeEffectHidden(edge.isAtTop, for: .top)
    }
}

extension View {
    /// Apply to a `ScrollView` whose first view has a `CoverBackdrop(…, extendsUnderTopBar: true)`.
    func jlHeroScrollEdge() -> some View {
        modifier(HeroScrollEdgeModifier())
    }
}
