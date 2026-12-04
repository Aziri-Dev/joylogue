import SwiftUI

extension View {
    /// The destination side of a zoom transition from a cover marked with
    /// `matchedTransitionSource(id:in:)`. With Reduce Motion (or no namespace) the push uses the
    /// automatic transition instead (plan §2.6, §3.3).
    func jlZoomDestination(id: Int, in namespace: Namespace.ID?) -> some View {
        modifier(ZoomDestinationModifier(id: id, namespace: namespace))
    }
}

private struct ZoomDestinationModifier: ViewModifier {
    let id: Int
    let namespace: Namespace.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if let namespace, !reduceMotion {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content.navigationTransition(.automatic)
        }
    }
}
