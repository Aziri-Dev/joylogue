import SwiftUI

/// A soft radial glow in the medallion's own metal behind it (Expo tints the badge screen with
/// `getBadgeAtmosphereColor`). Decorative; nothing is drawn on it but the medallion. Left out with
/// Reduce Transparency.
struct BadgeGlow: View {
    let tier: BadgeTier?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if !reduceTransparency {
            RadialGradient(
                colors: [BadgeMedallion.glowColor(for: tier).opacity(0.9), BadgeMedallion.glowColor(for: tier).opacity(0)],
                center: .center,
                startRadius: 0,
                endRadius: 150
            )
            .frame(width: 300, height: 300)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
