import SwiftUI

/// A badge's round medallion: its symbol on the accent when earned, dimmed with a lock when not.
/// Decorative: the title and state next to it carry the meaning (never color alone).
struct BadgeMedallion: View {
    let systemImage: String
    let isUnlocked: Bool
    var diameter: CGFloat = 52

    var body: some View {
        ZStack {
            Circle()
                .fill(isUnlocked ? JLColor.accent.opacity(0.18) : JLColor.surfaceElevated)
            Circle()
                .strokeBorder(isUnlocked ? JLColor.accent : JLColor.controlBorder, lineWidth: max(1.5, diameter / 30))
            Image(systemName: systemImage)
                .resizable()
                .scaledToFit()
                .fontWeight(.semibold)
                .frame(width: diameter * 0.42, height: diameter * 0.42)
                .foregroundStyle(isUnlocked ? JLColor.accent : JLColor.textTertiary)
            if !isUnlocked {
                Image(systemName: "lock.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: diameter * 0.18, height: diameter * 0.18)
                    .foregroundStyle(JLColor.textSecondary)
                    .padding(diameter * 0.06)
                    .background(JLColor.surface, in: .circle)
                    .offset(x: diameter * 0.32, y: diameter * 0.32)
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }
}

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

#Preview("Medallions") {
    HStack {
        BadgeMedallion(systemImage: "star.fill", isUnlocked: true)
        BadgeMedallion(systemImage: "link", isUnlocked: false, diameter: 120)
    }
    .padding()
    .background(JLColor.background)
}
