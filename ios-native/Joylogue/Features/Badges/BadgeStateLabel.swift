import SwiftUI

/// "Gold ★★★" / "Earned" / "Locked": the state as text plus tier stars.
struct BadgeStateLabel: View {
    let progress: BadgeProgress

    var body: some View {
        HStack(spacing: JLSpacing.xxSmall) {
            if let tier = progress.highestTier {
                Text(tier.label)
                if tier.stars > 0 {
                    HStack(spacing: 1) {
                        ForEach(0..<tier.stars, id: \.self) { _ in Image(systemName: "star.fill") }
                    }
                    .foregroundStyle(JLColor.warning)
                    .accessibilityHidden(true)
                }
            } else {
                Text("Locked")
            }
        }
    }
}
